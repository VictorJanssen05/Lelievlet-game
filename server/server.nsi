; Installer van de losse server (WP-8.5). Gemaakt door .github/workflows/release.yml:
;   makensis -DBRON=<map met Lelievlet.exe en Lelievlet.pck> -DUIT=<Lelievlet-Server-Setup.exe> server/server.nsi
; Eén vraag van Windows ("Ja"), verder geen keuzes. Opnieuw uitvoeren = bijwerken, de instellingen blijven.
; Stil installeren kan met /S.

Unicode true
!include "MUI2.nsh"
!include "x64.nsh"
!include "LogicLib.nsh"

!define NAAM "Lelievlet Server"
!define EXE "Lelievlet-Server.exe"
!define REG "Software\Microsoft\Windows\CurrentVersion\Uninstall\LelievletServer"

Name "${NAAM}"
OutFile "${UIT}"
InstallDir "$PROGRAMFILES64\${NAAM}"   ; vast: server/taak.xml verwacht het programma hier
RequestExecutionLevel admin
SetCompressor /SOLID lzma
AutoCloseWindow true
ShowInstDetails nevershow
BrandingText "Lelievlet op de Kralingse Plas"

!define MUI_INSTFILESPAGE_FINISHHEADER_TEXT "Klaar"
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Dutch"

!macro STOP_SERVER
  nsExec::Exec 'schtasks /End /TN "${NAAM}"'
  Pop $0
  nsExec::Exec 'taskkill /F /T /IM "${EXE}"'
  Pop $0
  Sleep 1500
!macroend

!macro MOET_LUKKEN wat
  Pop $0
  ${If} $0 != 0
    MessageBox MB_ICONSTOP "Installeren is niet gelukt bij: ${wat} (code $0)." /SD IDOK
    SetErrorLevel 2
    Abort
  ${EndIf}
!macroend

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "De server heeft een 64-bits Windows nodig." /SD IDOK
    Abort
  ${EndIf}
  SetRegView 64
  SetShellVarContext all
FunctionEnd

Function un.onInit
  SetRegView 64
  SetShellVarContext all
FunctionEnd

Section
  !insertmacro STOP_SERVER
  SetOutPath "$INSTDIR"
  File "/oname=${EXE}" "${BRON}/Lelievlet.exe"
  File "/oname=Lelievlet-Server.pck" "${BRON}/Lelievlet.pck"
  File "SERVER-LEESMIJ.txt"
  File "taak.xml"

  ; Instellingen en status. De server mag er schrijven, gewone gebruikers alleen in server.json.
  RMDir /r "$APPDATA\${NAAM}\update"   ; opnieuw installeren = schoon beginnen
  CreateDirectory "$APPDATA\${NAAM}\update"
  ${IfNot} ${FileExists} "$APPDATA\${NAAM}\server.json"
    FileOpen $1 "$APPDATA\${NAAM}\server.json" w
    FileWrite $1 '{"aan": true}'
    FileClose $1
  ${EndIf}
  nsExec::Exec 'icacls "$APPDATA\${NAAM}" /setowner "*S-1-5-32-544" /T /C'
  Pop $0
  nsExec::Exec 'icacls "$APPDATA\${NAAM}" /reset /T /C'
  Pop $0
  nsExec::Exec 'icacls "$APPDATA\${NAAM}" /inheritance:r /grant:r "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F" "*S-1-5-19:(OI)(CI)M" "*S-1-5-32-545:(OI)(CI)RX"'
  !insertmacro MOET_LUKKEN "de map voor de instellingen"
  nsExec::Exec 'icacls "$APPDATA\${NAAM}\server.json" /grant "*S-1-5-32-545:(R,W)"'
  !insertmacro MOET_LUKKEN "het instelbestand"

  ; Firewall: alleen dit programma en alleen deze poorten. Na een update draait de kopie in update\.
  nsExec::Exec 'netsh advfirewall firewall delete rule name="${NAAM}"'
  Pop $0
  nsExec::Exec 'netsh advfirewall firewall add rule name="${NAAM}" dir=in action=allow protocol=UDP localport=48777-48789 program="$INSTDIR\${EXE}" profile=any'
  !insertmacro MOET_LUKKEN "de firewall"
  nsExec::Exec 'netsh advfirewall firewall add rule name="${NAAM}" dir=in action=allow protocol=UDP localport=48777-48789 program="$APPDATA\${NAAM}\update\${EXE}" profile=any'
  !insertmacro MOET_LUKKEN "de firewall"

  ; De beheerpagina: alleen vanaf het eigen netwerk en Tailscale
  nsExec::Exec 'netsh advfirewall firewall add rule name="${NAAM}" dir=in action=allow protocol=TCP localport=48790 remoteip=localsubnet,100.64.0.0/10 program="$INSTDIR\${EXE}" profile=any'
  !insertmacro MOET_LUKKEN "de firewall"
  nsExec::Exec 'netsh advfirewall firewall add rule name="${NAAM}" dir=in action=allow protocol=TCP localport=48790 remoteip=localsubnet,100.64.0.0/10 program="$APPDATA\${NAAM}\update\${EXE}" profile=any'
  !insertmacro MOET_LUKKEN "de firewall"

  nsExec::Exec 'schtasks /Create /F /TN "${NAAM}" /XML "$INSTDIR\taak.xml"'
  !insertmacro MOET_LUKKEN "automatisch starten"
  nsExec::Exec 'schtasks /Run /TN "${NAAM}"'
  !insertmacro MOET_LUKKEN "de server starten"

  CreateDirectory "$SMPROGRAMS\${NAAM}"
  CreateShortCut "$SMPROGRAMS\${NAAM}\${NAAM}.lnk" "$INSTDIR\${EXE}" "--rendering-method gl_compatibility -- --serverbeheer"
  CreateShortCut "$SMPROGRAMS\${NAAM}\Uitleg.lnk" "$INSTDIR\SERVER-LEESMIJ.txt"
  CreateShortCut "$DESKTOP\${NAAM}.lnk" "$INSTDIR\${EXE}" "--rendering-method gl_compatibility -- --serverbeheer"

  WriteUninstaller "$INSTDIR\Verwijderen.exe"
  WriteRegStr HKLM "${REG}" "DisplayName" "${NAAM}"
  WriteRegStr HKLM "${REG}" "DisplayIcon" "$INSTDIR\${EXE}"
  WriteRegStr HKLM "${REG}" "Publisher" "Scouting Maasgroep 18"
  WriteRegStr HKLM "${REG}" "UninstallString" '"$INSTDIR\Verwijderen.exe"'
  WriteRegStr HKLM "${REG}" "QuietUninstallString" '"$INSTDIR\Verwijderen.exe" /S'
  WriteRegDWORD HKLM "${REG}" "NoModify" 1
  WriteRegDWORD HKLM "${REG}" "NoRepair" 1
SectionEnd

; Het beheervenster openen als de gewone gebruiker (via Verkenner), niet als beheerder
Function .onInstSuccess
  ${IfNot} ${Silent}
    Exec '"$WINDIR\explorer.exe" "$SMPROGRAMS\${NAAM}\${NAAM}.lnk"'
  ${EndIf}
FunctionEnd

Section "Uninstall"
  !insertmacro STOP_SERVER
  nsExec::Exec 'schtasks /Delete /F /TN "${NAAM}"'
  Pop $0
  nsExec::Exec 'netsh advfirewall firewall delete rule name="${NAAM}"'
  Pop $0
  Delete "$DESKTOP\${NAAM}.lnk"
  RMDir /r "$SMPROGRAMS\${NAAM}"
  RMDir /r "$APPDATA\${NAAM}"
  Delete "$INSTDIR\${EXE}"
  Delete "$INSTDIR\Lelievlet-Server.pck"
  Delete "$INSTDIR\SERVER-LEESMIJ.txt"
  Delete "$INSTDIR\taak.xml"
  Delete "$INSTDIR\Verwijderen.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKLM "${REG}"
SectionEnd
