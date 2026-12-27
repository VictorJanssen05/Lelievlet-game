@echo off
rem Bouwt de levels in stukken: Unreal start steeds opnieuw, zodat het geheugen niet volloopt.
rem Staat Unreal ergens anders, zet dan eerst UE_MAP op de map met Engine erin.
cd /d "%~dp0"
if "%UE_MAP%"=="" set "UE_MAP=C:\Program Files\Epic Games\UE_5.9"
set PLAS_BOUW_EN_SLUIT=1
rem Minder shaders tegelijk: scheelt geheugen, warmte en stroom. De pc viel twee keer uit tijdens het bouwen; daarom ook 4 van de 6 kernen (/affinity FF).
set "RUSTIG=-ini:Engine:[DevOptions.Shaders]:NumUnusedShaderCompilingThreads=8"
for /L %%i in (1,1,60) do (
	echo Ronde %%i
	if exist "Saved\bouw_verder.txt" del "Saved\bouw_verder.txt"
	start "" /wait /belownormal /affinity FF "%UE_MAP%\Engine\Binaries\Win64\UnrealEditor.exe" "%~dp0LelievletUnreal.uproject" -nosplash %RUSTIG%
	if not exist "Saved\bouw_verder.txt" goto klaar
)
echo Na 60 rondes nog niet klaar, zie bouwverslag.txt
exit /b 1
:klaar
type bouwverslag.txt | findstr /C:"MISLUKT" /C:"NIET KLAAR" /C:"scene staat"
