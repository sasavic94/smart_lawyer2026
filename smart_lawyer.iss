[Setup]
AppName=Smart Lawyer
AppVersion=1.0.0
AppPublisher=Smart Lawyer
DefaultDirName={autopf}\Smart Lawyer
DefaultGroupName=Smart Lawyer
OutputDir=output
OutputBaseFilename=SmartLawyerSetup
Compression=lzma
SolidCompression=yes
PrivilegesRequired=lowest
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Smart Lawyer"; Filename: "{app}\smart_lawyer.exe"
Name: "{autodesktop}\Smart Lawyer"; Filename: "{app}\smart_lawyer.exe"

[Run]
Filename: "{app}\smart_lawyer.exe"; Description: "تشغيل Smart Lawyer"; Flags: nowait postinstall skipifsilent
