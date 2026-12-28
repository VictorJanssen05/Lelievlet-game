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
function Nagekeken($wat) {      # klopt elk bestand met de lijst die erbij staat
	$bestanden = @(Get-Content "$thuis\lijst.txt" -Encoding UTF8 | Where-Object { $_ -match "^b " })
	$mis = 0
	foreach ($r in $bestanden) {
		$d = $r.Split(" ", 4)
		$pad = Join-Path $thuis $d[3]
		if (-not (Test-Path -LiteralPath $pad) -or (Get-FileHash -LiteralPath $pad).Hash -ne $d[2]) { $mis++; Write-Host "  anders: $($d[3])" }
	}
	Kijk "$wat, alle $($bestanden.Count) bestanden zijn goed" ($bestanden.Count -gt 0 -and $mis -eq 0)
}
function Nummer { ((Get-Content "$thuis\lijst.txt" -Encoding UTF8 | Select-Object -First 5) -match "^versie ") -replace "^versie ", "" }

# Bijwerken: eerst de vorige versie neerzetten die nog online staat, en dan doen wat een vriend doet: het spel gewoon starten
$nu = (Invoke-WebRequest "$adres/versie.txt" -UseBasicParsing).Content
if ($nu -is [byte[]]) { $nu = [Text.Encoding]::UTF8.GetString($nu) }
$nu = $nu.Split(" ")[1]
$namen = @((Invoke-RestMethod "https://api.github.com/repos/VictorJanssen05/Lelievlet-game/releases/tags/unreal" -Headers @{ Authorization = "Bearer $env:GH_TOKEN" }).assets.name)
$vorige = $namen | Where-Object { $_ -match "^lijst-(\d+)\.txt$" -and $Matches[1] -ne $nu } | ForEach-Object { [int]($_ -replace "\D", "") } | Sort-Object | Select-Object -Last 1
Write-Host "Online: $nu, vorige: $vorige"
if ($vorige) {
	$map = "$env:TEMP\vorige"
	New-Item -ItemType Directory -Force $map | Out-Null
	foreach ($n in $namen | Where-Object { $_ -eq "lijst-$vorige.txt" -or $_ -like "gegevens-$vorige.bin*" }) { Invoke-WebRequest "$adres/$n" -OutFile "$map\$n" -UseBasicParsing }
	$tijd = ((Get-Content "$map\lijst-$vorige.txt" -TotalCount 5) -match "^tijd ") -replace "^tijd ", ""
	[IO.File]::WriteAllText("$map\versie.txt", "$tijd $vorige lijst-$vorige.txt $((Get-FileHash "$map\lijst-$vorige.txt").Hash.ToLower())`n")
	$p = Start-Process $exe "/stil", "/niet-starten", "/bron=$map" -PassThru
	Kijk "versie $vorige staat er" ($p.WaitForExit(600000) -and $p.ExitCode -eq 0 -and (Nummer) -eq "$vorige")
	$klok = [Diagnostics.Stopwatch]::StartNew()
	$p = Start-Process "$thuis\Lelievlet.exe" "/stil", "/niet-starten" -PassThru
	Kijk "bijwerken naar $nu" ($p.WaitForExit(600000) -and $p.ExitCode -eq 0 -and (Nummer) -eq $nu)
	Write-Host ("  Duur: {0:N0} s" -f $klok.Elapsed.TotalSeconds)
	Get-Content "$thuis\starter.log" | ForEach-Object { Write-Host "         $_" }
	Nagekeken "bijgewerkt"
	$p = Start-Process "$thuis\Lelievlet.exe" "/verwijderen", "/stil" -PassThru
	[void]$p.WaitForExit(120000)
	for ($i = 0; $i -lt 60 -and (Test-Path "$thuis\lijst.txt"); $i++) { Start-Sleep 1 }
	Start-Sleep 3
	Kijk "verwijderd voor de volgende proef" (-not (Test-Path "$thuis\lijst.txt"))
	Remove-Item $map -Recurse
}

$klok = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process $exe "/stil", "/niet-starten" -PassThru
Kijk "installeren is binnen 20 minuten klaar" ($p.WaitForExit(1200000))
Write-Host ("  Duur: {0:N0} s" -f $klok.Elapsed.TotalSeconds)
if (Test-Path "$thuis\starter.log") { Get-Content "$thuis\starter.log" | ForEach-Object { Write-Host "         $_" } }
Kijk "zonder fout" ($p.ExitCode -eq 0)
$lijst = Get-Content "$thuis\lijst.txt" -Encoding UTF8
Nagekeken "nieuw geinstalleerd"
Kijk "uitleg, bronnen en licenties zitten erbij" ((Test-Path "$thuis\LEESMIJ.txt") -and (Test-Path "$thuis\BRONNEN.txt") -and (Test-Path "$thuis\Licenties\enet.txt"))
Write-Host ("  Op de schijf: {0:N0} MB" -f ((Get-ChildItem $thuis -Recurse -File | Measure-Object Length -Sum).Sum / 1MB))
# Zonder videokaart kan het beeld hier niet, maar ontbrekende onderdelen van Windows en gegevens van het spel vallen wel op
$start = Join-Path $thuis (($lijst | Where-Object { $_ -match "^start " }) -replace "^start ", "")
$p = Start-Process $start "-nullrhi", "-nosound", "-unattended" -WorkingDirectory (Split-Path $start) -PassThru
Kijk "het spel start en blijft een minuut draaien (zonder beeld)" (-not $p.WaitForExit(60000))
if ($p.HasExited) { Write-Host "  gestopt met code $($p.ExitCode)" } else { $p.Kill() }
Write-Host "KLAAR: $fout fout"
exit [int]($fout -gt 0)
