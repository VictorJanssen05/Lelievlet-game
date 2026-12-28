# Proef van de installatie met een nagemaakt spel, op een schone Windows van GitHub. Niet op je eigen pc: hij installeert en verwijdert echt.
#   proef.ps1 -Gereedschap <map met Lelievlet.exe en pakken.exe> -Werk <lege map>
param([Parameter(Mandatory)][string]$Gereedschap, [Parameter(Mandatory)][string]$Werk)
$ErrorActionPreference = "Stop"
$script:fout = 0
$thuis = "$env:LOCALAPPDATA\Programs\Lelievlet"
$start = "$thuis\L\B\Spel.exe"
$adres = "http://127.0.0.1:8765/"
$sleutel = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Lelievlet"
function Kijk($wat, $goed) {
	if ($goed) { Write-Host "  [PASS] $wat" } else { Write-Host "  [FAIL] $wat"; $script:fout++ }
}
function Doe($exe, [string[]]$met) {
	$p = Start-Process $exe $met -PassThru
	if (-not $p.WaitForExit(90000)) { $p.Kill(); return "blijft hangen" }
	Start-Sleep 1
	if (Test-Path "$thuis\starter.log") { Get-Content "$thuis\starter.log" | ForEach-Object { Write-Host "         $_" } }
	$p.ExitCode
}
function Gelijk($spel) { -not (Get-ChildItem $spel -Recurse -File | Where-Object { (Get-FileHash $_.FullName).Hash -ne (Get-FileHash (Join-Path $thuis $_.FullName.Substring((Resolve-Path $spel).Path.Length + 1))).Hash }) }

# twee versies van een spel dat alleen opschrijft dat het gestart is, en desgewenst open blijft
New-Item -ItemType Directory -Force $Werk, "$Werk\www" | Out-Null
$Werk = (Resolve-Path $Werk).Path
foreach ($v in 1, 2) {
	New-Item -ItemType Directory -Force "$Werk\s$v\L\B" | Out-Null
	Add-Type -OutputAssembly "$Werk\s$v\L\B\Spel.exe" -OutputType WindowsApplication -TypeDefinition "class S { static void Main(string[] a) { System.IO.File.AppendAllText(`"gestart.txt`", `"v$v `" + string.Join(`"|`", a) + `"\n`"); if (System.Array.IndexOf(a, `"-wacht`") >= 0) System.Threading.Thread.Sleep(20000); } }"
	Copy-Item "$Gereedschap\Lelievlet.exe" "$Werk\s$v\"
}
$b = New-Object byte[] 60000000
(New-Object Random 1).NextBytes($b)
[IO.File]::WriteAllBytes("$Werk\s1\L\d.ucas", $b)
[IO.File]::WriteAllBytes("$Werk\s2\L\d.ucas", [byte[]](7, 7, 7) + $b)
[IO.File]::AppendAllText("$Werk\s2\Lelievlet.exe", "nieuwer")      # de starter werkt ook zichzelf bij
Set-Content "$Werk\s1\weg.txt" "weg"
& "$Gereedschap\pakken.exe" "$Werk\s1" "$Werk\u1" 1.1 L/B/Spel.exe 25000000
Start-Sleep 2
& "$Gereedschap\pakken.exe" "$Werk\s2" "$Werk\u2" 1.2 L/B/Spel.exe 25000000
$server = Start-Process python -ArgumentList "`"$PSScriptRoot\proefserver.py`"", "`"$Werk\www`"" -PassThru -WindowStyle Hidden
Start-Sleep 2

Kijk "zonder internet en zonder spel: een foutcode, geen half spel" ((Doe "$Gereedschap\Lelievlet.exe" "/stil", "/bron=http://127.0.0.1:9/") -eq 1 -and -not (Test-Path $start))
Copy-Item "$Werk\u1\*" "$Werk\www"
# met venster, op een trage lijn, voor de foto
Set-Content "$Werk\www\traag" "1"
$p = Start-Process "$Gereedschap\Lelievlet.exe" "/bron=$adres", "/niet-starten" -PassThru
Start-Sleep 5
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$s = [Windows.Forms.Screen]::PrimaryScreen.Bounds
$foto = New-Object Drawing.Bitmap $s.Width, $s.Height
[Drawing.Graphics]::FromImage($foto).CopyFromScreen(0, 0, 0, 0, $foto.Size)
$foto.Save("$Werk\venster.png")
[void]$p.CloseMainWindow()
Kijk "het venster sluit met het kruisje" ($p.WaitForExit(20000))
Kijk "en dan is er nog niets geinstalleerd" (-not (Test-Path $start))
Remove-Item "$Werk\www\traag"

Kijk "installeren" ((Doe "$Gereedschap\Lelievlet.exe" "/stil", "/bron=$adres", "-kwaliteit=laag", '"twee woorden"') -eq 0)
Kijk "alle bestanden zijn goed" (Gelijk "$Werk\s1")
Kijk "het spel start, met wat erbij hoort" ((Get-Content "$thuis\L\B\gestart.txt" -Raw) -match "v1 -kwaliteit=laag\|twee woorden")
$snel = "$([Environment]::GetFolderPath('Desktop'))\Lelievlet.lnk", "$([Environment]::GetFolderPath('Programs'))\Lelievlet.lnk"
Kijk "snelkoppelingen op het bureaublad en in het startmenu" (@($snel | Where-Object { (New-Object -ComObject WScript.Shell).CreateShortcut($_).TargetPath -eq "$thuis\Lelievlet.exe" }).Count -eq 2)
Kijk "staat bij Geinstalleerde apps" ((Get-ItemProperty $sleutel).DisplayVersion -eq "1.1")
Kijk "zonder internet start het spel toch" ((Doe "$thuis\Lelievlet.exe" "/stil", "/bron=http://127.0.0.1:9/") -eq 0 -and @(Get-Content "$thuis\L\B\gestart.txt").Count -eq 2)

Copy-Item "$Werk\u2\*" "$Werk\www" -Force
$spel = Start-Process $start "-wacht" -WorkingDirectory "$thuis\L\B" -PassThru
Start-Sleep 1
Kijk "staat het spel nog open, dan wordt er niets veranderd" ((Doe "$thuis\Lelievlet.exe" "/stil", "/bron=$adres") -eq 0 -and (Get-ItemProperty $sleutel).DisplayVersion -eq "1.1")
$spel.WaitForExit()
Remove-Item $snel[0]
Kijk "bijwerken" ((Doe "$thuis\Lelievlet.exe" "/stil", "/bron=$adres") -eq 0 -and (Gelijk "$Werk\s2"))
Kijk "de nieuwe versie is gestart" ((Get-Content "$thuis\L\B\gestart.txt" -Tail 1) -match "^v2")
Kijk "er is maar een klein deel gedownload" ([int]([regex]::Match((Get-Content "$thuis\starter.log" -Raw), "gedownload (\d+) MB").Groups[1].Value) -le 6)
Kijk "wat niet meer meedoet is weg, en een weggegooide snelkoppeling komt niet terug" (-not (Test-Path "$thuis\weg.txt") -and -not (Test-Path $snel[0]))

New-Item -ItemType Directory -Force "$thuis\L\Saved" | Out-Null
Set-Content "$thuis\L\Saved\eigen.txt" "van de speler"
[void](Doe "$thuis\Lelievlet.exe" "/verwijderen", "/stil")
Start-Sleep 5
Kijk "verwijderen haalt alles weg behalve het eigen werk" (-not (Test-Path $start) -and -not (Test-Path "$thuis\Lelievlet.exe") -and -not (Test-Path $sleutel) -and -not (Test-Path $snel[1]) -and (Test-Path "$thuis\L\Saved\eigen.txt"))

$raar = "$Werk\naam.bin"
$b = [byte[]](0, 255, 200) + [Text.Encoding]::UTF8.GetBytes("C:\Users\Jo$([char]0xEB)l\a") + [Text.Encoding]::Unicode.GetBytes("C:\Users\Jo$([char]0xEB)l\b") + [byte[]](129, 0)
[IO.File]::WriteAllBytes($raar, $b)
& "$PSScriptRoot\naam_weg.ps1" $raar "Jo$([char]0xEB)l"
$na = [IO.File]::ReadAllBytes($raar)
Kijk "de gebruikersnaam gaat uit het programma, de rest blijft gelijk" ($na.Length -eq $b.Length -and $na[2] -eq 200 -and $na[$na.Length - 2] -eq 129 -and [Text.Encoding]::UTF8.GetString($na).Contains("C:\Users\xxxxx\a") -and [Text.Encoding]::Unicode.GetString($na, 3 + 17, 32).Contains("xxxx\b"))

Copy-Item "$Gereedschap\Lelievlet.exe" "$Werk\u2\"
Stop-Process $server
$thuis = "$Werk\Zo$([char]0xEB) map"
Kijk "van een usb-stick, zonder internet, in een map met een bijzondere naam" ((Doe "$Werk\u2\Lelievlet.exe" "/stil", "`"/map=$thuis`"") -eq 0 -and (Gelijk "$Werk\s2"))
Write-Host "KLAAR: $script:fout fout"
exit [int]($script:fout -gt 0)
