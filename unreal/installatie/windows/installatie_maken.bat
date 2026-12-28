@echo off
rem Maakt van het project de installatie voor Windows. Eerst moeten de levels gebouwd zijn.
rem   installatie_maken.bat <doelmap> <nummer, bijvoorbeeld 11.1> [alleen-inpakken]
rem Het resultaat staat in <doelmap>\installatie: Lelievlet.exe met alles wat hij nodig heeft, ook geschikt voor een usb-stick.
rem Staat Unreal ergens anders, zet dan eerst UE_MAP op de map met Engine erin.
setlocal
if "%~2"=="" echo Gebruik: installatie_maken.bat ^<doelmap^> ^<nummer^> [alleen-inpakken] & exit /b 1
if "%UE_MAP%"=="" set "UE_MAP=C:\Program Files\Epic Games\UE_5.9"
set "DOEL=%~f1"
set "PROJECT=%~dp0..\..\LelievletUnreal\LelievletUnreal.uproject"
set "SPEL=%DOEL%\Windows"
set "BIN=%SPEL%\LelievletUnreal\Binaries\Win64"
set "EXE=LelievletUnreal-Win64-Shipping.exe"
if /i "%~3"=="alleen-inpakken" goto inpakken

rem Shipping: kleiner en sneller, en het bewaart je voortgang in %%LOCALAPPDATA%%\LelievletUnreal in plaats van in de map van het spel
call "%UE_MAP%\Engine\Build\BatchFiles\RunUAT.bat" BuildCookRun -project="%PROJECT%" -noP4 -platform=Win64 -clientconfig=Shipping -build -cook -stage -pak -compressed -archive -archivedirectory="%DOEL%" -nodebuginfo -utf8output || goto mis

:inpakken
if not exist "%BIN%\%EXE%" echo Niet gevonden: %BIN%\%EXE% & goto mis
call "%~dp0starter_bouwen.bat" "%DOEL%\gereedschap" || goto mis
copy /y "%DOEL%\gereedschap\Lelievlet.exe" "%SPEL%\" >nul || goto mis

rem Uitleg, bronnen en licenties: die moeten met het spel mee
set "REPO=%~dp0..\..\.."
if not exist "%SPEL%\Licenties" mkdir "%SPEL%\Licenties"
copy /y "%~dp0..\mee\LEESMIJ.txt" "%SPEL%\" >nul || goto mis
copy /y "%~dp0..\mee\BRONNEN.txt" "%SPEL%\" >nul || goto mis
copy /y "%REPO%\assets\personen\LICENTIES.md" "%SPEL%\Licenties\mensen-en-bewegingen.txt" >nul || goto mis
copy /y "%REPO%\assets\bos\LICENTIES.md" "%SPEL%\Licenties\bomen.txt" >nul || goto mis
copy /y "%REPO%\assets\geluid\BRONNEN.md" "%SPEL%\Licenties\geluiden.txt" >nul || goto mis
copy /y "%REPO%\assets\fonts\OFL.txt" "%SPEL%\Licenties\letter-fredoka.txt" >nul || goto mis
copy /y "%REPO%\data\naamfilter\BRONNEN.txt" "%SPEL%\Licenties\naamfilter.txt" >nul || goto mis
copy /y "%REPO%\unreal\zeilkern\net\enet\LICENSE" "%SPEL%\Licenties\enet.txt" >nul || goto mis

rem De onderdelen van Visual C++ naast het spel zetten: dan hoeft niemand ze als beheerder te installeren
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
set "CRT="
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do for /d %%v in ("%%i\VC\Redist\MSVC\14*") do for /d %%c in ("%%v\x64\Microsoft.VC*.CRT") do set "CRT=%%c"
if not defined CRT echo De onderdelen van Visual C++ zijn niet gevonden & goto mis
copy /y "%CRT%\*.dll" "%BIN%\" >nul || goto mis

rem Visual Studio zet het pad van de broncode in het programma: de gebruikersnaam van deze pc eruit, even lang zodat er niets verschuift
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0naam_weg.ps1" "%BIN%\%EXE%" || goto mis

if exist "%DOEL%\installatie\versie.txt" del "%DOEL%\installatie\versie.txt"
"%DOEL%\gereedschap\pakken.exe" "%SPEL%" "%DOEL%\installatie" %~2 LelievletUnreal/Binaries/Win64/%EXE% || goto mis
copy /y "%DOEL%\gereedschap\Lelievlet.exe" "%DOEL%\installatie\" >nul || goto mis
echo Klaar: %DOEL%\installatie
exit /b 0
:mis
echo MISLUKT
exit /b 1
