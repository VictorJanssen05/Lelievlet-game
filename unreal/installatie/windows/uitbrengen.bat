@echo off
rem Zet een installatie online in de voorlopige release "unreal", waar Lelievlet.exe kijkt. Pas na een goede test.
rem   uitbrengen.bat <map installatie> <nummer>
rem Nodig: gh, ingelogd met schrijfrechten op de repo. Het Godot-spel kijkt naar de nieuwste gewone release en merkt hier niets van.
setlocal
if "%~2"=="" echo Gebruik: uitbrengen.bat ^<map installatie^> ^<nummer^> & exit /b 1
set "MAP=%~f1"
set "REPO=VictorJanssen05/Lelievlet-game"
for %%f in (Lelievlet.exe versie.txt lijst-%~2.txt gegevens-%~2.bin server-%~2.zip server-versie.txt) do if not exist "%MAP%\%%f" echo Niet gevonden: %MAP%\%%f & goto mis
findstr /c:" %~2 lijst-%~2.txt " "%MAP%\versie.txt" >nul || (echo versie.txt hoort niet bij %~2 & goto mis)
findstr /b /c:"%~2 " "%MAP%\server-versie.txt" | findstr /c:" server-%~2.zip " >nul || (echo server-versie.txt hoort niet bij %~2 & goto mis)
gh release view unreal -R %REPO% >nul 2>&1 || gh release create unreal -R %REPO% --target main --prerelease --latest=false --title "Lelievlet (Unreal)" --notes-file "%~dp0..\mee\downloadpagina.md" || goto mis
rem De server van Clubhuis haalt zijn eigen pakket op (server_pakken.ps1): dat staat klaar voor de spelers overstappen
gh release upload unreal "%MAP%\server-%~2.zip" -R %REPO% --clobber || goto mis
for %%f in ("%MAP%\gegevens-%~2.bin*") do echo %%~nxf & gh release upload unreal "%%f" -R %REPO% --clobber || goto mis
gh release upload unreal "%MAP%\lijst-%~2.txt" "%MAP%\Lelievlet.exe" -R %REPO% --clobber || goto mis
rem Vanaf nu krijgt iedereen deze versie, en als allerlaatste werkt de server zichzelf bij
gh release upload unreal "%MAP%\versie.txt" -R %REPO% --clobber || goto mis
gh release upload unreal "%MAP%\server-versie.txt" -R %REPO% --clobber || goto server
echo Klaar: https://github.com/%REPO%/releases/download/unreal/Lelievlet.exe
exit /b 0
:server
echo MISLUKT: het spel staat online, maar server-versie.txt niet. Zet die meteen nog online, anders blijft de server op de oude versie
exit /b 1
:mis
echo MISLUKT, versie.txt is niet vernieuwd: spelers merken hier niets van
exit /b 1
