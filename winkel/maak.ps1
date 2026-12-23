# Maakt het pakket voor de Microsoft Store (release.yml). Het pakket is niet ondertekend: dat doet Microsoft na de keuring.
param([Parameter(Mandatory)][string]$Bron, [Parameter(Mandatory)][string]$Uit)   # map met Lelievlet.exe en .pck; pad van de .msix
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true
$sdk = (Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\makeappx.exe" | Sort-Object { [version]$_.Directory.Parent.Name } | Select-Object -Last 1).DirectoryName
$id = Get-Content "$PSScriptRoot\identiteit.json" -Raw -Encoding utf8 | ConvertFrom-Json

# versie.txt: "<tijd> <commit> <godot> <sha256> <nummer>". Een proefbouw heeft geen nummer. De Store wil vier delen, het laatste 0.
$nummer = ((Get-Content "$Bron\versie.txt" -Raw).Trim() -split " ")[4]
$versie = if ($nummer) { "$nummer.0.0" } else { "1.0.0.0" }

$map = Join-Path ([IO.Path]::GetTempPath()) "winkel-pakket"
Remove-Item $map -Recurse -Force -ErrorAction SilentlyContinue
New-Item $map -ItemType Directory | Out-Null
Copy-Item "$Bron\Lelievlet.exe", "$Bron\Lelievlet.pck" $map
Copy-Item "$PSScriptRoot\plaatjes" $map -Recurse
# Hieraan ziet de opstarter (scripts/launcher/launcher.gd) dat de Store de updates doet
Set-Content "$map\winkel.txt" "Dit spel komt uit de Microsoft Store en wordt daar bijgewerkt."

$xml = Get-Content "$PSScriptRoot\AppxManifest.xml" -Raw -Encoding utf8
$in = @{ NAAM = $id.naam; UITGEVER = $id.uitgever; UITGEVER_NAAM = $id.uitgever_naam; TITEL = $id.titel; VERSIE = $versie }
foreach ($k in $in.Keys) { $xml = $xml.Replace("@$k@", [Security.SecurityElement]::Escape($in[$k])) }
[IO.File]::WriteAllText("$map\AppxManifest.xml", $xml)

$pri = Join-Path ([IO.Path]::GetTempPath()) "winkel-pri.xml"
& "$sdk\makepri.exe" createconfig /cf $pri /dq nl-NL /pv 10.0.0 /o
# Alles in één resources.pri: losse bestanden per schermgrootte horen bij een bundel en worden hier niet gelezen
$cf = [xml](Get-Content $pri -Raw)
$cf.SelectNodes("//packaging") | ForEach-Object { [void]$_.ParentNode.RemoveChild($_) }
$cf.Save($pri)
& "$sdk\makepri.exe" new /pr $map /cf $pri /mn "$map\AppxManifest.xml" /of "$map\resources.pri" /o
& "$sdk\makeappx.exe" pack /d $map /p $Uit /o
Write-Host "Gemaakt: $Uit, versie $versie"
