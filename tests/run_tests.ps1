# Runs every AutoIt unit test (tests\test_*.au3), every PowerShell test (tests\test_*.ps1) and, if present, the art check. Exit code = number of failing files.
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$autoit = 'C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe'
$failed = 0
foreach ($t in Get-ChildItem tests\test_*.au3 | Sort-Object Name) {
    $out = & $autoit /ErrorStdOut $t.FullName 2>&1 | Out-String
    $code = $LASTEXITCODE
    $last = ($out.Trim() -split "`r?`n")[-1]
    if ($code -ne 0) { $failed++; Write-Output "== $($t.Name): FAILED (exit $code)"; Write-Output $out }
    else { Write-Output "== $($t.Name): $last" }
}
foreach ($t in Get-ChildItem tests\test_*.ps1 | Sort-Object Name) {
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $t.FullName 2>&1 | Out-String
    $code = $LASTEXITCODE
    if ($code -ne 0) { $failed++; Write-Output "== $($t.Name): FAILED (exit $code)"; Write-Output $out }
    else { Write-Output "== $($t.Name): $((($out.Trim()) -split "`r?`n")[-1])" }
}
if (Test-Path tests\check_art.py) {
    $out = & python tests\check_art.py 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { $failed++; Write-Output "== check_art.py: FAILED"; Write-Output $out }
    else { Write-Output "== check_art.py: $((($out.Trim()) -split "`r?`n")[-1])" }
}
Write-Output "RESULT: $failed failing file(s)"
exit $failed
