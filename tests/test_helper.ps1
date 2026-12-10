# Tests for tools\WizPalHelper.ps1. Prints PASS/FAIL lines, then ALL PASS (n). Exit code = number of failures.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$helper = Join-Path $root 'tools\WizPalHelper.ps1'
$script:pass = 0
$script:fail = 0
function Check([bool]$ok, [string]$what) {
    if ($ok) { $script:pass++; Write-Output "PASS $what" } else { $script:fail++; Write-Output "FAIL $what" }
}
function Done {
    if ($script:fail -eq 0) { Write-Output "ALL PASS ($script:pass)" } else { Write-Output "$script:fail FAILED, $script:pass passed" }
    exit $script:fail
}

if (-not (Test-Path $helper)) { Check $false 'helper exists'; Done }
. $helper

# --- hashes
Check (('{0:X8}' -f [WizData]::PropHash('std::string', 'm_behaviorName')) -eq 'BA9B842C') 'PropHash std::string m_behaviorName = BA9B842C'
Check (('{0:X8}' -f [WizData]::StringId('Strength')) -ne '00000000') 'StringId gives a value'

# --- KIWAD fixture: one zlib entry holding a BINd root object with a 1-bit bool (so the next
# property starts unaligned and its size counts the padding), an unsigned int and a string.
function U32([uint32]$v) { [BitConverter]::GetBytes($v) }
$hBool = [WizData]::PropHash('bool', 'm_exclusivePet')
$hWow = [WizData]::PropHash('unsigned int', 'm_wowFactor')
$hStr = [WizData]::PropHash('std::string', 'm_sHatchRate')
$obj = New-Object System.Collections.Generic.List[byte]
$obj.AddRange([byte[]](U32 0x12345678)); $obj.AddRange([byte[]](U32 312))               # type, size from here
$obj.AddRange([byte[]](U32 65)); $obj.AddRange([byte[]](U32 $hBool)); $obj.Add(1)     # bool = 1 (1 bit + 7 pad)
$obj.AddRange([byte[]](U32 103)); $obj.AddRange([byte[]](U32 $hWow)); $obj.AddRange([byte[]](U32 9))
$obj.AddRange([byte[]](U32 112)); $obj.AddRange([byte[]](U32 $hStr)); $obj.Add(10); $obj.AddRange([Text.Encoding]::ASCII.GetBytes('1260m'))
$bind = [byte[]]([Text.Encoding]::ASCII.GetBytes('BINd') + (U32 7) + $obj.ToArray())

$ms = New-Object IO.MemoryStream
$ds = New-Object IO.Compression.DeflateStream($ms, [IO.Compression.CompressionMode]::Compress)
$ds.Write($bind, 0, $bind.Length); $ds.Close()
$z = [byte[]](@(0x78, 0x9C) + $ms.ToArray() + @(0, 0, 0, 0))
$name = [Text.Encoding]::ASCII.GetBytes("ObjectData/Pets/Test.xml`0")
$dataOff = 14 + 21 + $name.Length
$wad = New-Object System.Collections.Generic.List[byte]
$wad.AddRange([Text.Encoding]::ASCII.GetBytes('KIWAD')); $wad.AddRange([byte[]](U32 2)); $wad.AddRange([byte[]](U32 1)); $wad.Add(0)
$wad.AddRange([byte[]](U32 $dataOff)); $wad.AddRange([byte[]](U32 $bind.Length)); $wad.AddRange([byte[]](U32 $z.Length)); $wad.Add(1)
$wad.AddRange([byte[]](U32 0)); $wad.AddRange([byte[]](U32 $name.Length)); $wad.AddRange($name); $wad.AddRange($z)
$tmpWad = Join-Path $env:TEMP "wizpal_test_$PID.wad"
[IO.File]::WriteAllBytes($tmpWad, $wad.ToArray())
try {
    $es = [WizData]::ReadWad($tmpWad)
    Check ($es.Count -eq 1 -and $es[0].Name -eq 'ObjectData/Pets/Test.xml' -and $es[0].Compressed) 'ReadWad lists the fixture entry'
    $bytes = [WizData]::Entry($tmpWad, 'ObjectData/Pets/Test.xml')
    Check ($null -ne $bytes -and $bytes.Length -eq $bind.Length) 'Entry inflates the fixture entry'
    $o = [WizData]::ParseBind($bytes)
    Check ([WizData]::Int($o[$hWow]) -eq 9) 'ParseBind: m_wowFactor = 9 after an unaligned bool'
    Check ([WizData]::Int($o[$hBool]) -eq 1) 'ParseBind: bool = 1'
    Check ([WizData]::Str($o[$hStr]) -eq '1260m') 'ParseBind: string round-trips'
    Check ([WizData]::Str([WizData]::Find($o, $hStr)) -eq '1260m') 'Find locates a property'
} finally { Remove-Item $tmpWad -ErrorAction SilentlyContinue }
Check ([WizData]::ParseDuration('16d0h0m') -eq 1382400 -and [WizData]::ParseDuration('1d12h0s') -eq 129600 -and [WizData]::ParseDuration('5m') -eq 300 -and [WizData]::ParseDuration('x') -eq -1) 'ParseDuration'

# --- ocr on the saved pet window capture (gitignored, so skipped on other PCs)
$cap = Join-Path $root '.superpowers\captures\petstats.png'
if (Test-Path $cap) {
    $ocrOut = Join-Path $env:TEMP "wizpal_ocr_$PID.txt"
    $ErrorActionPreference = 'Continue'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $helper ocr -Png $cap -Regions 'species:440,98,250,30' -Out $ocrOut 2>&1 | Out-Null
    $code = $LASTEXITCODE
    $lines = @(if (Test-Path $ocrOut) { [IO.File]::ReadAllLines($ocrOut) })
    Remove-Item $ocrOut -ErrorAction SilentlyContinue
    Check ($code -eq 0 -and $lines.Count -eq 3 -and ($lines | ForEach-Object { ($_ -split "`t")[1] }) -join ',' -eq '2,3,4') "ocr: exit 0, one line per scale 2,3,4 (exit $code, $($lines.Count) lines)"
    # the _RL_Normalise rules: upper case, AE -> E, 0 -> O, 1 -> I, 5 -> S, letters only
    $norm = @($lines | ForEach-Object { ((($_ -split "`t", 3)[-1]).ToUpper() -replace [string][char]0xC6, 'E' -replace '0', 'O' -replace '1', 'I' -replace '5', 'S') -replace '[^A-Z]', '' })
    Check (@($norm | Where-Object { $_ -like '*FRILLAS*' }).Count -ge 1) "ocr reads FRILLAS on some scale ($($norm -join ' / '))"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $helper ocr -Png $cap -Regions 'bad' -Out $ocrOut 2>&1 | Out-Null
    Check ($LASTEXITCODE -eq 1) 'ocr: bad region exits 1'
    $ErrorActionPreference = 'Stop'
} else { Write-Output 'SKIP ocr: .superpowers\captures\petstats.png not found' }

# --- real install
$game = 'C:\ProgramData\KingsIsle Entertainment\Wizard101'
if (-not (Test-Path "$game\Data\GameData\Root.wad")) { Write-Output 'SKIP real-install block: Root.wad not found'; Done }

$out = Join-Path $env:TEMP "wizpal_cache_$PID"
$ErrorActionPreference = 'Continue' # stderr from the child powershell is expected below
try {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $log = & powershell -NoProfile -ExecutionPolicy Bypass -File $helper build -Game $game -Out $out 2>&1 | Out-String
    $code = $LASTEXITCODE
    Write-Output "build took $([int]$sw.Elapsed.TotalSeconds) s"
    Check ($code -eq 0) "build exits 0 (got $code)"
    if ($code -ne 0) { Write-Output $log; Done }

    function Rows($f) {
        $l = [IO.File]::ReadAllLines((Join-Path $out $f), [Text.Encoding]::UTF8)
        $h = $l[0] -split "`t"
        foreach ($line in $l[1..($l.Count - 1)]) {
            $c = $line -split "`t"; $r = [ordered]@{}
            for ($i = 0; $i -lt $h.Count; $i++) { $r[$h[$i]] = $c[$i] }
            [pscustomobject]$r
        }
    }
    $pets = @(Rows 'pets.tsv')
    Check ($pets.Count -gt 1000) "pets.tsv has $($pets.Count) rows (> 1000)"
    $byName = @{}; foreach ($p in $pets) { $byName[$p.name] = $p }
    Check ($byName['Rain Gnome'].wow -eq '9') 'Rain Gnome wow 9'
    Check ($byName['Frontier Dragon'].wow -eq '10') 'Frontier Dragon wow 10'
    Check (@($pets | Where-Object { $_.exclusive -eq '1' }).Count -gt 0) 'some pet is exclusive'
    Check (@($pets | Where-Object { [int]$_.wow -lt 0 -or [int]$_.wow -gt 10 }).Count -eq 0) 'every wow is 0-10'
    Check (@($pets | Where-Object { $_.exclusive -notin '0', '1' }).Count -eq 0) 'every exclusive is 0/1'
    Check (@($pets.name | Sort-Object -Unique).Count -eq $pets.Count) 'pet names are unique'
    Check (@($pets | Where-Object { $_.name -match ' \(2\)$' }).Count -gt 0) 'a duplicate name became "Name (2)"'
    $pg2 = $byName['Piggle']
    Check ($pg2.template -eq 'Piggle' -and $pg2.school -eq 'Myth' -and $pg2.wow -eq '1') "Piggle is the template named Piggle ($($pg2.template), $($pg2.school), $($pg2.wow))"
    $cols = 'wow', 'exclusive', 'school', 'egg', 'hatch', 'talents', 'derby'
    $copies = 0
    foreach ($d in $pets) {
        if ($d.name -notmatch '^(.*) \(\d+\)$') { continue }
        $b = $byName[$Matches[1]]
        if ($b -and -not ($cols | Where-Object { $b.$_ -ne $d.$_ })) { $copies++ }
    }
    Check ($copies -eq 0) "no '(n)' row is an exact copy of its base row ($copies)"
    Check (@($pets | Where-Object { $_.hatch -in '', '0s' }).Count -eq 0) 'no pet has an empty or 0s hatch'

    $talRows = @(Rows 'talents.tsv')
    $tal = @{}; foreach ($t in $talRows) { $tal[$t.name] = $t }
    Check ($tal.Count -eq $talRows.Count) 'talent names are unique'
    $talHead = [IO.File]::ReadAllLines((Join-Path $out 'talents.tsv'), [Text.Encoding]::UTF8)[0]
    Check ($talHead -eq "name`ttemplate`teffect`tstat1`tstat2`tstat3`tmod`tkind`tschool`tperpoint`tunit") 'talents.tsv header'
    Check ($tal['Pain-Giver'].unit -eq 'pct') 'Pain-Giver unit pct'
    Check ($tal['Mana Gift'].kind -eq 'mana' -and $tal['Mana Gift'].unit -eq 'flat' -and $tal['Mana Gift'].perpoint -ne '') 'Mana Gift unit flat'
    Check (@($talRows | Where-Object { ($_.perpoint -eq '') -ne ($_.unit -eq '') }).Count -eq 0) 'unit is empty exactly when perpoint is'
    $pool = @($pets | ForEach-Object { $_.talents -split ','; $_.derby -split ',' } | Where-Object { $_ -and -not $tal.ContainsKey($_) })
    Check ($pool.Count -eq 0) "every pet talent-pool name is in talents.tsv ($($pool.Count) missing)"
    $pg = $tal['Pain-Giver']
    Check ("$($pg.stat1),$($pg.stat2),$($pg.stat3),$($pg.mod),$($pg.perpoint)" -eq 'Strength,Will,Power,0.5,0.01') "Pain-Giver formula ($($pg.stat1),$($pg.stat2),$($pg.stat3),$($pg.mod),$($pg.perpoint))"
    $pb = $tal['Pain-Bringer']
    Check ($pb.perpoint -eq '0.005') 'Pain-Bringer perpoint 0.005'
    $sp = $tal['Spell-Proof']
    Check ("$($sp.stat1),$($sp.stat2),$($sp.stat3),$($sp.mod),$($sp.perpoint),$($sp.kind)" -eq 'Agility,Strength,Power,0.5,0.016,resist') "Spell-Proof formula ($($sp.stat1),$($sp.stat2),$($sp.stat3),$($sp.mod),$($sp.perpoint),$($sp.kind))"
    $sg = $tal['Storm-Giver']
    Check ($sg.kind -eq 'damage' -and $sg.school -eq 'Storm' -and $sg.perpoint -eq '0.01') 'Storm-Giver damage, Storm, 0.01'
    Check ($pg.school -eq 'All') 'Pain-Giver school All'
    Check (@($tal.Values | Where-Object { $_.kind -eq 'maycast' -and $_.perpoint -eq '' }).Count -gt 0) 'may-cast talents have no formula'
    Check ($byName['Rain Gnome'].talents -ne '') 'Rain Gnome has a talent pool'

    $plants = @(Rows 'plants.tsv')
    Check ($plants.Count -gt 0) "plants.tsv has $($plants.Count) rows"
    Check (@($plants | Where-Object { -not ([int]$_.seconds -gt 0) }).Count -eq 0) 'every plant stage has seconds > 0'

    $lv = @(Rows 'levels.tsv')
    Check ($lv.Count -eq 7 -and $lv[0].index -eq '1' -and $lv[0].name -eq 'Baby' -and $lv[0].xp -eq '125') 'levels.tsv: 7 levels, Baby needs 125'

    $png = Join-Path $out 'icons\Art_Pet_Strength.png'
    $ok = $false
    if (Test-Path $png) { Add-Type -AssemblyName System.Drawing; $img = [Drawing.Image]::FromFile($png); $ok = $img.Width -gt 0 -and $img.Height -gt 0; $img.Dispose() }
    Check $ok 'icons\Art_Pet_Strength.png loads as an image'

    $stamp = [IO.File]::ReadAllLines((Join-Path $out 'stamp.txt'))
    Check ($stamp[-1] -eq 'helper|1') 'stamp.txt ends with helper|1'
    Check ($stamp[0] -match '^Root\.wad\|\d+\|\d{14}$' -and $stamp[1] -match '^_Shared-WorldData\.wad\|') 'stamp.txt wad lines'
    Check (-not (Test-Path (Join-Path $out '*.tmp'))) 'no .tmp files left'

    # A missing install fails with exit 1 and error.txt
    $bad = Join-Path $env:TEMP "wizpal_bad_$PID"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $helper build -Game "$bad\nogame" -Out $bad 2>&1 | Out-Null
    Check ($LASTEXITCODE -eq 1 -and (Test-Path "$bad\error.txt")) 'missing install: exit 1 with error.txt'
    Remove-Item $bad -Recurse -Force -ErrorAction SilentlyContinue
    & powershell -NoProfile -ExecutionPolicy Bypass -File $helper nope 2>&1 | Out-Null
    Check ($LASTEXITCODE -eq 2) 'unknown command exits 2'
} finally { Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue }
Done
