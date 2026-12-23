# Proef van het Store-pakket op een schone Windows van GitHub (release.yml): installeren, starten, een spel openzetten, verwijderen.
# Niet op je eigen pc draaien: hij vertrouwt een proefcertificaat en verwijdert het spel weer.
param([Parameter(Mandatory)][string]$Pakket)
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true
$script:mislukt = 0
function Wacht($wat, $sec, [scriptblock]$klopt) {
  $t = Get-Date
  $fout = ""
  while (((Get-Date) - $t).TotalSeconds -lt $sec) {
    $ok = $false
    try { $ok = [bool](& $klopt) } catch { $fout = "$_" }
    if ($ok) { Write-Host ("  [PASS] {0} ({1:n1} s)" -f $wat, ((Get-Date) - $t).TotalSeconds); return }
    Start-Sleep -Milliseconds 500
  }
  Write-Host "  [FAIL] $wat  $fout"
  $script:mislukt++
}
function Zoek {
  $u = New-Object Net.Sockets.UdpClient
  try {
    $u.Client.ReceiveTimeout = 1000
    $b = [Text.Encoding]::ASCII.GetBytes("LELIEVLET?")
    [void]$u.Send($b, $b.Length, "127.0.0.1", 48777)
    $van = New-Object Net.IPEndPoint([Net.IPAddress]::Any, 0)
    [Text.Encoding]::UTF8.GetString($u.Receive([ref]$van)) | ConvertFrom-Json
  } finally { $u.Close() }
}

# Alleen voor de proef: een kopie ondertekenen met een eigen certificaat. In het echt doet de Store dit.
$id = Get-Content "$PSScriptRoot\identiteit.json" -Raw -Encoding utf8 | ConvertFrom-Json
$kopie = Join-Path ([IO.Path]::GetTempPath()) "proef.msix"
Copy-Item $Pakket $kopie -Force
$cert = New-SelfSignedCertificate -Type Custom -Subject $id.uitgever -KeyUsage DigitalSignature -CertStoreLocation "Cert:\CurrentUser\My" `
  -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3", "2.5.29.19={text}")
$cer = Join-Path ([IO.Path]::GetTempPath()) "proef.cer"
Export-Certificate -Cert $cert -FilePath $cer | Out-Null
Import-Certificate -FilePath $cer -CertStoreLocation "Cert:\LocalMachine\TrustedPeople" | Out-Null
$signtool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\signtool.exe" | Sort-Object { [version]$_.Directory.Parent.Name } | Select-Object -Last 1
& $signtool.FullName sign /fd SHA256 /sha1 $cert.Thumbprint $kopie

Import-Module Appx -UseWindowsPowerShell -WarningAction SilentlyContinue
Add-AppxPackage $kopie
$p = Get-AppxPackage $id.naam
if (-not $p) { Write-Host "  [FAIL] installeren"; exit 1 }
Write-Host "  [PASS] geinstalleerd: $($p.PackageFullName)"
Wacht "staat in het startmenu" 20 { Get-StartApps | Where-Object AppID -eq "$($p.PackageFamilyName)!Lelievlet" }
Wacht "firewallregel voor samen zeilen" 20 {
  Get-NetFirewallRule -Direction Inbound | Where-Object { $_.Group -like "*$($id.naam)*" -or $_.DisplayName -like "*$($id.titel)*" }
}

function Start-Spel($opties) {
  Invoke-CommandInDesktopPackage -PackageFamilyName $p.PackageFamilyName -AppId Lelievlet -Command "$($p.InstallLocation)\Lelievlet.exe" -Args $opties
}
$gebruiker = "Godot\app_userdata\Lelievlet op de Kralingse Plas"
$mappen = "$env:LOCALAPPDATA\Packages\$($p.PackageFamilyName)\LocalCache\Roaming\$gebruiker", "$env:APPDATA\$gebruiker"
function Lees($naam) { $mappen | ForEach-Object { Get-Content "$_\$naam" -Raw -Encoding utf8 -ErrorAction SilentlyContinue } }

# Na 3000 beeldjes netjes afsluiten: pas dan staat het hele logboek op de schijf
Start-Spel "--headless --quit-after 3000"
Wacht "het spel start en laat updates aan de Store over" 90 { (Lees "update_status.txt") -match "Microsoft Store" }
Wacht "het hoofdmenu draait en sluit weer af" 180 { -not (Get-Process Lelievlet -ErrorAction SilentlyContinue) }
Wacht "geen fouten in het logboek" 5 { $l = "$(Lees 'logs\godot.log')"; $l -match "Lelievlet versie" -and $l -notmatch "SCRIPT ERROR" }
if ($script:mislukt) { Lees "logs\godot.log" }
Wacht "niets gedownload" 1 { -not ($mappen | Where-Object { Test-Path "$_\spel" }) }
Get-Process Lelievlet -ErrorAction SilentlyContinue | Stop-Process -Force

Start-Spel "--headless -- --server --wifi --naam=Proef --poort=48780 --sleutel=proef --wind=3"
Wacht "een spel openzetten: gevonden op het netwerk" 90 { (Zoek).naam -eq "Proef" }
Get-Process Lelievlet -ErrorAction SilentlyContinue | Stop-Process -Force
if ($script:mislukt) { $mappen | ForEach-Object { Get-ChildItem $_ -Recurse -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName }; Lees "logs\godot.log"; Get-NetFirewallRule -Direction Inbound | Where-Object DisplayName -match "elievlet" | Format-List DisplayName, Group, Owner }

Start-Sleep 2
Remove-AppxPackage $p.PackageFullName
Wacht "verwijderen lukt" 20 { -not (Get-AppxPackage $id.naam) }
exit $script:mislukt
