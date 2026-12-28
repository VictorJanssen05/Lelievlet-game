# Haalt de echte download van GitHub op en installeert hem, op een schone Windows van GitHub. Niet op je eigen pc: hij vervangt het spel dat er staat.
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$fout = 0
$adres = "https://github.com/VictorJanssen05/Lelievlet-game/releases/download/unreal"
$thuis = "$env:LOCALAPPDATA\Programs\Lelievlet"
$exe = "$env:TEMP\Lelievlet.exe"
function Kijk($wat, $goed) {
	if ($goed) { Write-Host "  [PASS] $wat" } else { Write-Host "  [FAIL] $wat"; $script:fout++ }
}
try { Invoke-WebRequest "$adres/Lelievlet.exe" -OutFile $exe -UseBasicParsing } catch { Write-Host "Er staat nog niets online: $_"; exit 0 }
$klok = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process $exe "/stil", "/niet-starten" -PassThru
Kijk "installeren is binnen 20 minuten klaar" ($p.WaitForExit(1200000))
Write-Host ("  Duur: {0:N0} s" -f $klok.Elapsed.TotalSeconds)
if (Test-Path "$thuis\starter.log") { Get-Content "$thuis\starter.log" | ForEach-Object { Write-Host "         $_" } }
Kijk "zonder fout" ($p.ExitCode -eq 0)
$lijst = Get-Content "$thuis\lijst.txt" -Encoding UTF8
$bestanden = @($lijst | Where-Object { $_ -match "^b " })
$mis = 0
foreach ($r in $bestanden) {
	$d = $r.Split(" ", 4)
	$pad = Join-Path $thuis $d[3]
	if (-not (Test-Path -LiteralPath $pad) -or (Get-FileHash -LiteralPath $pad).Hash -ne $d[2]) { $mis++; Write-Host "  anders: $($d[3])" }
}
Kijk "alle $($bestanden.Count) bestanden zijn goed" ($bestanden.Count -gt 0 -and $mis -eq 0)
Kijk "uitleg, bronnen en licenties zitten erbij" ((Test-Path "$thuis\LEESMIJ.txt") -and (Test-Path "$thuis\BRONNEN.txt") -and (Test-Path "$thuis\Licenties\enet.txt"))
Write-Host ("  Op de schijf: {0:N0} MB" -f ((Get-ChildItem $thuis -Recurse -File | Measure-Object Length -Sum).Sum / 1MB))
# Zonder videokaart kan het beeld hier niet, maar ontbrekende onderdelen van Windows en gegevens van het spel vallen wel op
$start = Join-Path $thuis (($lijst | Where-Object { $_ -match "^start " }) -replace "^start ", "")
$p = Start-Process $start "-nullrhi", "-nosound", "-unattended" -WorkingDirectory (Split-Path $start) -PassThru
Kijk "het spel start en blijft een minuut draaien (zonder beeld)" (-not $p.WaitForExit(60000))
if ($p.HasExited) { Write-Host "  gestopt met code $($p.ExitCode)" } else { $p.Kill() }
Write-Host "KLAAR: $fout fout"
exit [int]($fout -gt 0)
