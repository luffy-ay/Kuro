#ifndef AppVersion
  #define AppVersion "2.3.7"
#endif

#ifndef SourceDir
  #define SourceDir "..\build\windows\x64\runner\Release"
#endif

#define AppName "Kuro"
#define AppPublisher "Kuro contributors (fork of Zangetsu)"

[Setup]
AppId={{8E6B3A92-4C1F-4D7A-9B2E-5F1A0C3D7E84}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL=https://github.com/luffy-ay/Kuro
AppSupportURL=https://github.com/luffy-ay/Kuro/issues
AppUpdatesURL=https://github.com/luffy-ay/Kuro/releases
DefaultDirName={autopf}\Kuro
DefaultGroupName=Kuro
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\release
OutputBaseFilename=Kuro-{#AppVersion}-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\kuro.exe
CloseApplications=yes
RestartApplications=no
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Kuro"; Filename: "{app}\kuro.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\Kuro"; Filename: "{app}\kuro.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\kuro.exe"; Description: "{cm:LaunchProgram,Kuro}"; Flags: nowait postinstall skipifsilent
