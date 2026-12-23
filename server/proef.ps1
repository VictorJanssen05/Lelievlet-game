# Proef van de installer op een schone Windows-computer van GitHub (release.yml). Niet op je eigen pc draaien:
# hij installeert en verwijdert de server echt.
param([Parameter(Mandatory)][string]$Setup)
$ErrorActionPreference = "Stop"
$naam = "Lelievlet Server"
$prog = "$env:ProgramFiles\$naam"
$data = "$env:ProgramData\$naam"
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
  $script:mislukt++   # doorgaan, dan laat één ronde alles zien
  Get-Content "$data\server.log", "$data\status.json" -ErrorAction SilentlyContinue
  schtasks /Query /TN $naam /V /FO LIST
  Get-Process "Lelievlet-Server" -IncludeUserName -ErrorAction SilentlyContinue | Format-Table Id, UserName, Path -AutoSize | Out-String | Write-Host
}
function Status { Get-Content "$data\status.json" -Raw -Encoding utf8 | ConvertFrom-Json }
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
function Installeer {
  $p = Start-Process $Setup "/S" -Wait -PassThru
  if ($p.ExitCode -ne 0) { Write-Host "  [FAIL] installer gaf code $($p.ExitCode)"; exit 1 }
}

Installeer
Wacht "server staat aan na installeren" 90 { (Status).aan }
Wacht "gevonden op het netwerk" 20 { (Zoek).poort -eq 48780 }
Wacht "draait als Local Service, niet als beheerder" 10 {
  $p = @(Get-CimInstance Win32_Process -Filter "Name='Lelievlet-Server.exe'")
  $p.Count -eq 2 -and -not ($p | Where-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid).Sid -ne "S-1-5-19" })
}
Wacht "gewone gebruikers mogen instellingen wijzigen, maar niets in update\ zetten" 5 {
  $u = "S-1-5-32-545"
  $mag = { param($p) (Get-Acl $p).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) |
    Where-Object { $_.IdentityReference.Value -eq $u -and ($_.FileSystemRights -band [Security.AccessControl.FileSystemRights]::WriteData) } }
  (& $mag "$data\server.json") -and -not (& $mag "$data\update") -and -not (& $mag $data)
}
Wacht "firewallregels" 5 { @(Get-NetFirewallRule -DisplayName $naam).Count -eq 4 }
Wacht "beheerpagina: inloggen met de code en de stand opvragen" 20 {
  $code = (Get-Content "$data\beheer.json" -Raw -Encoding utf8 | ConvertFrom-Json).code
  $kop = @{ "X-Lelievlet" = "beheer" }
  $null = Invoke-WebRequest "http://127.0.0.1:48790/api/in" -Method Post -Headers $kop -Body (@{ code = $code } | ConvertTo-Json) -ContentType "application/json" -SessionVariable web -UseBasicParsing
  $pagina = Invoke-WebRequest "http://127.0.0.1:48790/" -UseBasicParsing
  $pagina.Content -match "beheer.js" -and (Invoke-RestMethod "http://127.0.0.1:48790/api/stand" -Headers $kop -WebSession $web).aan
}
[IO.File]::WriteAllText("$data\server.json", '{"aan": true, "naam": "Proef", "wind": 3}')
Wacht "instelling werkt meteen" 10 { (Zoek).naam -eq "Proef" }
Installeer
Wacht "opnieuw installeren bewaart de instellingen" 90 { (Zoek).naam -eq "Proef" }
Start-Process "$prog\Verwijderen.exe" "/S" -Wait
Wacht "verwijderen laat niets achter" 60 {
  schtasks /Query /TN $naam 2>$null | Out-Null
  $taak = $LASTEXITCODE -eq 0
  -not $taak -and -not (Test-Path $prog) -and -not (Test-Path $data) -and
  -not (Get-Process "Lelievlet-Server" -ErrorAction SilentlyContinue) -and
  -not (Get-NetFirewallRule -DisplayName $naam -ErrorAction SilentlyContinue)
}
Write-Host "DONE: $script:mislukt failure(s)"
exit [int]($script:mislukt -gt 0)
