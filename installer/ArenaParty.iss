; Установщик Arena Party (Inno Setup 6). Сборка: ISCC.exe installer\ArenaParty.iss
; Перед этим игру нужно выгрузить из Godot в ..\Сборка\ArenaParty.exe (пресет "Windows Desktop").
#define AppName "Arena Party"
#define AppVersion "0.2.0"

[Setup]
AppId={{6B1E0C74-3F52-4C8A-9D7E-0A1B2C3D4E5F}
AppName={#AppName}
AppVersion={#AppVersion}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\..\Сборка
OutputBaseFilename=ArenaParty_Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppName}

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "Создать ярлык на рабочем столе"; GroupDescription: "Ярлыки:"

[Files]
Source: "..\..\Сборка\ArenaParty.exe"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\ArenaParty.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\ArenaParty.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\ArenaParty.exe"; Description: "Запустить Arena Party"; Flags: nowait postinstall skipifsilent