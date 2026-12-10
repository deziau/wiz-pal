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
Check ([WizData]::StampText("A|1|2`r`nB|missing|", 'x', 'y') -ceq "A|1|2`r`nB|missing|`r`nhelper|2`r`n") 'StampText: a given stamp as it is, plus helper|2'
Check ([WizData]::StampText('', "$env:TEMP\nope_$PID\Root.wad", "$env:TEMP\nope_$PID\_Shared-WorldData.wad") -ceq "Root.wad|missing|`r`n_Shared-WorldData.wad|missing|`r`nhelper|2`r`n") 'StampText: no stamp given, the helper stamps the wads'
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

# Runs the helper's ocr on a capture; map region name -> its readings (text after "name<TAB>scale<TAB>").
function Ocr([string]$png, [string]$regions, [string[]]$extra = @()) {
    $o = Join-Path $env:TEMP "wizpal_ocr2_$PID.txt"
    $ErrorActionPreference = 'Continue'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $helper ocr -Png $png -Regions $regions -Out $o @extra 2>&1 | Out-Null
    $script:ocrCode = $LASTEXITCODE
    $m = @{}
    if (Test-Path $o) { foreach ($l in [IO.File]::ReadAllLines($o)) { $p = $l -split "`t", 3; $m[$p[0]] = @($m[$p[0]]) + $p[2] | Where-Object { $null -ne $_ } } }
    Remove-Item $o -ErrorAction SilentlyContinue
    $m
}

# --- dark and ink regions on the hatch captures (gitignored, so skipped on other PCs)
$kiosk = Join-Path $root '.superpowers\captures\kiosk.png'
$own = Join-Path $root '.superpowers\captures\hatch_own.png'
if ((Test-Path $kiosk) -and (Test-Path $own)) {
    $m = Ocr $kiosk 'st:258,79,116,18:dark;epic:95,210,235,20:ink;rare:95,352,235,20:ink;common:95,458,235,20:ink;uncommon:95,387,235,20:ink;ultra:95,494,235,20:ink;learned:95,245,235,20:ink;long:437,529,235,20:ink'
    Check ($script:ocrCode -eq 0 -and @($m['st']).Count -eq 3) "ocr dark region: exit 0, three readings (exit $script:ocrCode)"
    Check (@($m['st'] | Where-Object { $_ -match '\b239\b' }).Count -ge 2) "dark region reads Strength 239 twice ($($m['st'] -join ' / '))"
    $ink = "$($m['epic']),$($m['rare']),$($m['common']),$($m['uncommon']),$($m['ultra'])"
    Check ($ink -eq '29 223 0 0,34 268 0 0,54 417 0 0,72 549 0 0,87 591 0 0') "ink: dark width and count per rarity word, no yellow ($ink)"
    Check ("$($m['learned']),$($m['long'])" -eq '235 4226 60 454,235 3741 142 909') "ink: yellow width and count of learned names Defender, Defender's Rampart ($($m['learned']),$($m['long']))"
    $m = Ocr $own 'a:437,423,235,20:ink;b:100,286,10,10:ink'
    Check ("$($m['a']),$($m['b'])" -eq '86 595 0 0,0 0 0 0') "ink on the own-pets window, and an empty region ($($m['a']),$($m['b']))"
} else { Write-Output 'SKIP ink: hatch captures not found' }

# _RL_NormGlyph and _RL_Digits (src\ReadLogic.au3) ported, to check the font digits against a HUD capture.
function NormGlyph([string[]]$rows) {
    $iy = @(for ($y = 0; $y -lt $rows.Count; $y++) { if ($rows[$y].Contains('1')) { $y } })
    if ($iy.Count -eq 0) { return '' }
    $y0 = $iy[0]; $h = $iy[-1] - $y0 + 1
    $x0 = ($rows | Where-Object { $_.Contains('1') } | ForEach-Object { $_.IndexOf('1') } | Measure-Object -Minimum).Minimum
    $x1 = ($rows | ForEach-Object { $_.LastIndexOf('1') } | Measure-Object -Maximum).Maximum
    $w = $x1 - $x0 + 1
    $nw = [Math]::Min(16, [Math]::Max(1, [Math]::Floor($w * 16 / $h + 0.5))); $off = [Math]::Floor((16 - $nw) / 2)
    -join @(for ($y = 0; $y -lt 16; $y++) {
        $r = $rows[$y0 + [Math]::Floor(($y + 0.5) * $h / 16)]
        for ($x = 0; $x -lt 16; $x++) { if ($x -lt $off -or $x -ge $off + $nw) { '0' } else { $r[$x0 + [int][Math]::Floor(($x - $off + 0.5) * $w / $nw)] } }
    })
}
function Digits([string[]]$rows, $masks) {
    $norm = @{}; foreach ($k in $masks.Keys) { $norm[$k] = NormGlyph ($masks[$k] -split '\|') }
    $out = ''; $x0 = -1; $script:digitScores = @()
    for ($x = 0; $x -le $rows[0].Length; $x++) {
        $col = $x -lt $rows[0].Length -and @($rows | Where-Object { $_[$x] -eq '1' }).Count -gt 0
        if ($col -and $x0 -lt 0) { $x0 = $x }
        if ($col -or $x0 -lt 0) { continue }
        $g = @($rows | ForEach-Object { $_.Substring($x0, $x - $x0) }); $x0 = -1
        $iy = @(for ($y = 0; $y -lt $g.Count; $y++) { if ($g[$y].Contains('1')) { $y } })
        if ((($g -join '') -replace '0', '').Length -lt 15 -or $iy[-1] - $iy[0] + 1 -lt 11) { continue }
        $n = NormGlyph $g
        $sc = @(foreach ($k in $norm.Keys) { $d = 0; for ($i = 0; $i -lt 256; $i++) { if ($n[$i] -ne $norm[$k][$i]) { $d++ } }; [pscustomobject]@{ K = $k; D = $d } }) | Sort-Object D
        $script:digitScores += "$($sc[0].K):$($sc[0].D)/$($sc[1].D)"
        if ($sc[0].D -gt 40 -or $sc[1].D - $sc[0].D -lt 12) { return '' }
        $out += $sc[0].K
    }
    $out
}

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

    $dg = @(Rows 'digits.tsv')
    Check ($dg.Count -eq 10 -and ($dg.digit -join '') -eq '0123456789' -and @($dg | Where-Object { $_.rows -notmatch '^[01]+(\|[01]+)*$' -or $_.rows -notmatch '1' }).Count -eq 0) "digits.tsv: digits 0-9 as 0/1 rows ($($dg.Count) rows)"
    # The energy number on the saved HUD capture (gitignored) against the font digits, by the _RL_Digits rules
    $hud = Join-Path $root '.superpowers\captures\game.png'
    if ((Test-Path $hud) -and $dg.Count -eq 10) {
        Add-Type -AssemblyName System.Drawing
        $bm = New-Object Drawing.Bitmap $hud
        $box = @(for ($y = 546; $y -le 561; $y++) { -join @(for ($x = 46; $x -le 88; $x++) { $c = $bm.GetPixel($x, $y); if ($c.R -gt 170 -and $c.G -gt 150 -and $c.B -lt 110) { '1' } else { '0' } }) })
        $bm.Dispose()
        $masks = @{}; foreach ($d in $dg) { $masks[$d.digit] = $d.rows }
        $got = Digits $box $masks
        Check ($got -eq '13') "energy globe on game.png reads 13 (got '$got'; $script:digitScores)"
    } else { Write-Output 'SKIP energy globe: .superpowers\captures\game.png not found' }

    $png = Join-Path $out 'icons\Art_Pet_Strength.png'
    $ok = $false
    if (Test-Path $png) { Add-Type -AssemblyName System.Drawing; $img = [Drawing.Image]::FromFile($png); $ok = $img.Width -gt 0 -and $img.Height -gt 0; $img.Dispose() }
    Check $ok 'icons\Art_Pet_Strength.png loads as an image'

    # Wow badges on the hatch captures against the built icons: "best score second", best clearly below second
    if ((Test-Path $kiosk) -and (Test-Path $own)) {
        $badges = 'wl:115,120,21,20:badge;wr:673,120,21,20:badge'
        $ic = @('-Icons', (Join-Path $out 'icons'))
        $got = New-Object Collections.Generic.List[string]
        foreach ($pair in @(@($kiosk, 8, 10), @($own, 9, 8))) {
            $m = Ocr $pair[0] $badges $ic
            foreach ($k in 'wl', 'wr') {
                $f = "$($m[$k])" -split ' '
                $want = if ($k -eq 'wl') { $pair[1] } else { $pair[2] }
                Check ($f.Count -eq 3 -and [int]$f[0] -eq $want -and [double]$f[1] -le 30 -and [double]$f[2] -ge 1.25 * [double]$f[1]) "badge $k on $(Split-Path -Leaf $pair[0]): Wow $want clearly best ($($m[$k]))"
                $got.Add("$($m[$k])")
            }
        }
        Write-Output "badge scores: $($got -join ' / ')"
        $m = Ocr (Join-Path $root '.superpowers\captures\game.png') $badges $ic
        $f = "$($m['wl'])" -split ' '
        Check ($f.Count -eq 3 -and [double]$f[1] -gt 30) "badge on the plain HUD is no match ($($m['wl']))"
        $m = Ocr $kiosk $badges @('-Icons', (Join-Path $env:TEMP "wizpal_noicons_$PID"))
        Check ("$($m['wl'])" -eq '' -and $script:ocrCode -eq 0) 'badge without icons: empty reading, exit 0'
    } else { Write-Output 'SKIP badges: hatch captures not found' }

    $stampLines = [IO.File]::ReadAllLines((Join-Path $out 'stamp.txt'))
    Check ($stampLines[-1] -eq 'helper|2') 'stamp.txt ends with helper|2'
    Check ($stampLines[0] -match '^Root\.wad\|\d+\|\d{14}$' -and $stampLines[1] -match '^_Shared-WorldData\.wad\|') 'stamp.txt wad lines'
    Check (-not (Test-Path (Join-Path $out '*.tmp'))) 'no .tmp files left'

    # Wiz Pal passes its own stamp (AutoIt's FileGetTime, which can differ from .NET's by an hour across DST): it is
    # written as given, plus helper|2
    $given = "Root.wad|5|20260610083336`r`n_Shared-WorldData.wad|missing|"
    $out2 = Join-Path $env:TEMP "wizpal_cache2_$PID"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $helper build -Game $game -Out $out2 -Stamp $given 2>&1 | Out-Null
    $got = if (Test-Path "$out2\stamp.txt") { [IO.File]::ReadAllText("$out2\stamp.txt") } else { '' }
    Check ($LASTEXITCODE -eq 0 -and $got -ceq "$given`r`nhelper|2`r`n") "a passed stamp is written verbatim ($($got -replace "`r`n", ' / '))"
    Remove-Item $out2 -Recurse -Force -ErrorAction SilentlyContinue

    # A missing install fails with exit 1 and error.txt
    $bad = Join-Path $env:TEMP "wizpal_bad_$PID"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $helper build -Game "$bad\nogame" -Out $bad 2>&1 | Out-Null
    Check ($LASTEXITCODE -eq 1 -and (Test-Path "$bad\error.txt")) 'missing install: exit 1 with error.txt'
    Remove-Item $bad -Recurse -Force -ErrorAction SilentlyContinue
    & powershell -NoProfile -ExecutionPolicy Bypass -File $helper nope 2>&1 | Out-Null
    Check ($LASTEXITCODE -eq 2) 'unknown command exits 2'
} finally { Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue }
Done
