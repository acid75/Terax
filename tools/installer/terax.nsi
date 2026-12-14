Unicode true
!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "x64.nsh"

!ifndef VERSION
!error "Define VERSION, PAYLOAD, OUTPUT and MANIFEST with build-installer.ps1"
!endif
Name "Terax"
OutFile "${OUTPUT}"
InstallDir "$LOCALAPPDATA\Programs\Terax"
InstallDirRegKey HKCU "Software\Terax\Installer" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
BrandingText "Terax · Tus archivos. De un equipo al otro."
Icon "..\..\windows\runner\resources\app_icon.ico"
UninstallIcon "..\..\windows\runner\resources\app_icon.ico"
VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=1034 "ProductName" "Terax"
VIAddVersionKey /LANG=1034 "FileDescription" "Instalador de Terax para Windows x64"
VIAddVersionKey /LANG=1034 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=1034 "LegalCopyright" "Copyright 2026 acid75"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\terax.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Abrir Terax"
!define MUI_FINISHPAGE_RUN_NOTCHECKED
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "..\..\LICENSE"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "Spanish"

!macro CheckRunning
  System::Call 'kernel32::OpenMutexW(i 0x100000, i 0, w "Local\TeraxDesktopInstance-v1") p.r0'
  ${If} $0 != 0
    System::Call 'kernel32::CloseHandle(p r0)'
    MessageBox MB_OK|MB_ICONEXCLAMATION "Terax está abierto. En la bandeja de Windows, elige Salir y vuelve a intentarlo." /SD IDOK
    SetErrorLevel 2
    Abort
  ${EndIf}
!macroend

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_OK|MB_ICONSTOP "Terax requiere Windows de 64 bits." /SD IDOK
    SetErrorLevel 3
    Abort
  ${EndIf}
  SetShellVarContext current
  !insertmacro CheckRunning
FunctionEnd

Function un.onInit
  SetShellVarContext current
  !insertmacro CheckRunning
FunctionEnd

Section "Terax (obligatorio)" MainSection
  SectionIn RO
  !insertmacro CheckRunning
  SetOutPath "$INSTDIR"
  File /r "${PAYLOAD}\*.*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\Terax"
  CreateShortcut "$SMPROGRAMS\Terax\Terax.lnk" "$INSTDIR\terax.exe"
  CreateShortcut "$SMPROGRAMS\Terax\Desinstalar Terax.lnk" "$INSTDIR\Uninstall.exe"
  WriteRegStr HKCU "Software\Terax\Installer" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "DisplayName" "Terax"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "Publisher" "acid75"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "DisplayIcon" "$INSTDIR\terax.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "UninstallString" '$\"$INSTDIR\Uninstall.exe$\"'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "QuietUninstallString" '$\"$INSTDIR\Uninstall.exe$\" /S'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "URLInfoAbout" "https://github.com/acid75/Terax"
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "NoRepair" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax" "EstimatedSize" ${PAYLOAD_KB}
SectionEnd

Section /o "Acceso directo en el escritorio" DesktopSection
  CreateShortcut "$DESKTOP\Terax.lnk" "$INSTDIR\terax.exe"
SectionEnd

Section "Uninstall"
  !insertmacro CheckRunning
  ; Delete only shipped files. Never recursively erase user-created content.
  !include "${MANIFEST}"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\Terax\Terax.lnk"
  Delete "$SMPROGRAMS\Terax\Desinstalar Terax.lnk"
  RMDir "$SMPROGRAMS\Terax"
  Delete "$DESKTOP\Terax.lnk"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Terax"
  DeleteRegKey HKCU "Software\Terax\Installer"
SectionEnd
