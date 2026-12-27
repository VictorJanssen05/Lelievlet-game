@echo off
rem Bouwt Lelievlet.exe (de starter) en pakken.exe met Visual Studio.  starter_bouwen.bat <doelmap>
setlocal
if "%~1"=="" echo Geef een doelmap & exit /b 1
if not exist "%~f1" mkdir "%~f1"
set "UIT=%~f1"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VS=%%i"
if not defined VS echo Visual Studio met C++ niet gevonden & exit /b 1
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
set "TIJDELIJK=%UIT%\bouw_tijdelijk"
if not exist "%TIJDELIJK%" mkdir "%TIJDELIJK%"
pushd "%~dp0..\starter"
set "VLAGGEN=/nologo /std:c++20 /O2 /MT /EHsc /utf-8 /W3 /DNOMINMAX /DUNICODE /D_UNICODE /D_WIN32_WINNT=0x0A00"
rc /nologo /fo "%TIJDELIJK%\starter.res" starter.rc || goto mis
cl %VLAGGEN% /Fo"%TIJDELIJK%\\" pakken.cpp lijst.cpp som.cpp /Fe"%UIT%\pakken.exe" || goto mis
cl %VLAGGEN% /Fo"%TIJDELIJK%\\" starter.cpp venster.cpp web.cpp plek.cpp bijwerken.cpp lijst.cpp som.cpp "%TIJDELIJK%\starter.res" /Fe"%UIT%\Lelievlet.exe" /link /SUBSYSTEM:WINDOWS /MANIFEST:NO winhttp.lib ole32.lib shell32.lib uuid.lib comctl32.lib gdi32.lib user32.lib advapi32.lib || goto mis
popd
rmdir /s /q "%TIJDELIJK%"
exit /b 0
:mis
popd
echo De starter bouwen is mislukt
exit /b 1
