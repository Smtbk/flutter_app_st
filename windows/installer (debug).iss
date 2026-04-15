#define MyAppName "SoscTuner(Debug)"
#define MyAppVersion "1.1.14"
#define MyAppExeName "SoscTuner.exe"

[Setup]
AppId=2e4e5740-23a8-11f1-b635-c9ef342d1417
AppName={#MyAppName}
UninstallDisplayName={#MyAppName}
UninstallDisplayIcon={app}\{#MyAppExeName}
AppVersion={#MyAppVersion}
AppPublisher=User068
DefaultDirName={autopf}\{#MyAppName}
PrivilegesRequired=admin
OutputDir=..\build\windows\installer
OutputBaseFilename={#MyAppName}-Setup-{#MyAppVersion}-x64
SetupIconFile=..\assets\installer.ico
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DisableDirPage=auto
DisableProgramGroupPage=auto

[InstallDelete]
Type: filesandordirs; Name: "{app}\*"

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}";

[Files]
; Все пути — ОТНОСИТЕЛЬНО корня репозитория (или от .iss, если он в подпапке)
Source: "..\build\windows\x64\runner\Debug\data\*"; DestDir: "{app}\data"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\build\windows\x64\runner\Debug\flutter_libserialport_plugin.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Debug\flutter_windows.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Debug\serialport.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Debug\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion

; Visual C++ redist — лучше скачать/положить в репозиторий или использовать [Run] для установки vcredist
; Но если хочешь оставить — положи файлы рядом с .iss, например в redist/
Source: "redist\msvcp140d.dll";     DestDir: "{app}"; Flags: ignoreversion
Source: "redist\vcruntime140d.dll";  DestDir: "{app}"; Flags: ignoreversion
Source: "redist\vcruntime140_1d.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "redist\ucrtbased.dll"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange('SoscTuner', '&', '&&')}}"; Flags: nowait postinstall skipifsilent