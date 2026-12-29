# Bouwt de losse server voor Windows en pakt hem in voor de release "unreal". De server op stam haalt hem daar zelf op.
#   powershell -NoProfile -ExecutionPolicy Bypass -File server_pakken.ps1 <doelmap> <nummer, hetzelfde als het spel>
# Resultaat: server-<nummer>.zip en server-versie.txt. Zet server-versie.txt als allerlaatste online, na versie.txt van het spel.
param([Parameter(Mandatory)][string]$Doel, [Parameter(Mandatory)][string]$Nummer, [string]$Repo)
$ErrorActionPreference = 'Stop'
if ($Nummer -notmatch '^\d+(\.\d+)*$') { throw 'het nummer klopt niet' }
if (-not $Repo) { $Repo = "$PSScriptRoot\..\..\.." }
$Repo = (Resolve-Path $Repo).Path; $K = "$Repo\unreal\zeilkern"
New-Item -ItemType Directory -Force $Doel | Out-Null; $Doel = (Resolve-Path $Doel).Path
$werk = "$Doel\server-bouw"; if (Test-Path $werk) { Remove-Item -Recurse -Force $werk }
New-Item -ItemType Directory "$werk\obj", "$werk\in\naamfilter", "$werk\in\pagina" | Out-Null
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual C++ niet gevonden' }
cmd /c "`"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul && set" | ForEach-Object { if ($_ -match '^([^=]+)=(.*)$') { Set-Item "env:$($Matches[1])" $Matches[2] } }
$bron = @(Get-ChildItem "$K\net\*.cpp", "$K\server\*.cpp" | Where-Object Name -notlike 'test_*' | ForEach-Object FullName)
$bron += "$K\eigen\eigen_staat.cpp", "$K\eigen\ontvangst.cpp", "$K\eigen\zeiler.cpp", "$K\server\test_verbind.cpp"
Push-Location "$werk\obj"; $ErrorActionPreference = 'Continue'
try {
  & cl /nologo /c /std:c++20 /O2 /MT /EHsc /utf-8 /bigobj /MP4 /W1 /DNOMINMAX /DWIN32_LEAN_AND_MEAN /D_USE_MATH_DEFINES /D_CRT_SECURE_NO_WARNINGS "/I$K" "/I$K\net\enet\include" "/external:I$K\server\derden" /external:W0 $bron | Out-Host
  if ($LASTEXITCODE) { throw 'vertalen is mislukt' }
  $samen = @(Get-ChildItem *.obj | Where-Object { $_.BaseName -notin 'server_main', 'test_verbind' } | ForEach-Object Name)
  $libs = 'ws2_32.lib', 'winmm.lib', 'iphlpapi.lib', 'advapi32.lib', 'bcrypt.lib'
  foreach ($p in @(@('server_main', 'lelievlet-unreal-server'), @('test_verbind', 'verbind'))) {
    & link /nologo "/OUT:$werk\in\$($p[1]).exe" "$($p[0]).obj" $samen $libs | Out-Host
    if ($LASTEXITCODE) { throw "koppelen van $($p[1]) is mislukt" }
  }
} finally { Pop-Location; $ErrorActionPreference = 'Stop' }
if ((Get-Content "$K\net\afspraken.h" -Raw) -notmatch 'constexpr int VERSIE = (\d+);') { throw 'berichtenversie niet gevonden' }
$berichten = $Matches[1]
$commit = git -C $Repo rev-parse HEAD
Set-Content "$werk\in\versie.txt" "Unreal versie $Nummer, berichtenversie $berichten, commit $commit" -Encoding ASCII
Copy-Item "$Repo\data\naamfilter\*.txt" "$werk\in\naamfilter"; Copy-Item "$K\server\pagina\*" "$werk\in\pagina" -Recurse
$zip = "$Doel\server-$Nummer.zip"; if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive "$werk\in\*" $zip
# <nummer> <berichtenversie> <bestand> <bytes> <sha256>
Set-Content "$Doel\server-versie.txt" "$Nummer $berichten server-$Nummer.zip $((Get-Item $zip).Length) $((Get-FileHash $zip).Hash.ToLower())" -Encoding ASCII
"Klaar: $zip"; Get-Content "$Doel\server-versie.txt"
