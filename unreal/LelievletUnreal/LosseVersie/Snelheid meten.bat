@echo off
cd /d "%~dp0"
echo De vlet vaart drie keer zelf een rondje: eerst hoog, dan midden, dan laag. Dat duurt ongeveer vijf minuten.
echo Doe intussen niets anders op deze computer en houd hem aan de oplader.
for %%K in (hoog midden laag) do start "" /wait LelievletUnreal.exe -proefvaart -kwaliteit=%%K -windowed -ResX=1920 -ResY=1080
echo.
type "LelievletUnreal\Beelden\hoog\proefvaart.txt"
echo.
type "LelievletUnreal\Beelden\midden\proefvaart.txt"
echo.
type "LelievletUnreal\Beelden\laag\proefvaart.txt"
echo.
echo Maak een foto van dit scherm, dat is alles.
pause
