@echo off
rem Start het spel rechtstreeks uit de werkkopie, zonder installatie.
if "%UE_MAP%"=="" set "UE_MAP=C:\Program Files\Epic Games\UE_5.9"
start "" "%UE_MAP%\Engine\Binaries\Win64\UnrealEditor.exe" "%~dp0LelievletUnreal.uproject" -game -nosplash -fullscreen -ResX=1920 -ResY=1080
