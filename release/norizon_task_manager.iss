; The installer, made with Inno Setup 6: https://jrsoftware.org/isinfo.php
; Build Norizon Task Manager first. The README says how.

#define Handle FileOpen(SourcePath + "..\version.txt")
#define Version Trim(FileRead(Handle))
#expr FileClose(Handle)

[Setup]
; Never change this, or Windows takes a new version for another program.
AppId={{8F0B1D52-6C0E-4B7B-9C39-5A1D2E7F4C16}
AppName=Norizon Task Manager
AppVersion={#Version}
AppVerName=Norizon Task Manager {#Version}
AppPublisher=Noiraverse
AppPublisherURL=https://github.com/kynthesis/NorizonTaskManager
AppSupportURL=https://github.com/kynthesis/NorizonTaskManager/issues
AppUpdatesURL=https://github.com/kynthesis/NorizonTaskManager/releases
VersionInfoVersion={#Version}
; It installs for one person, so Windows doesn't ask for an administrator. With /ALLUSERS it does, and installs for everyone.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
DefaultDirName={autopf}\Norizon Task Manager
DisableDirPage=auto
DisableProgramGroupPage=yes
DisableReadyPage=yes
; PrepareToInstall closes Norizon Task Manager. Windows' own way fails on ARM, because it also wants to end a service that has the file open.
CloseApplications=no
WizardStyle=modern
SetupIconFile=norizon_task_manager.ico
UninstallDisplayIcon={app}\NorizonTaskManager.exe
UninstallDisplayName=Norizon Task Manager
OutputDir=..\build
OutputBaseFilename=NorizonTaskManager-Setup
Compression=lzma2
SolidCompression=yes

[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "..\build\NorizonTaskManager.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE.md"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "..\libraries\noice\NOTICES.txt"; DestDir: "{app}"; Flags: ignoreversion

; Until version 0.1.23 it was called Task Radar. An update stays in the folder of the old version, and takes away what has the old name.
[InstallDelete]
Type: files; Name: "{app}\TaskRadar.exe"
Type: files; Name: "{autoprograms}\Task Radar.lnk"
Type: files; Name: "{autodesktop}\Task Radar.lnk"

[Icons]
Name: "{autoprograms}\Norizon Task Manager"; Filename: "{app}\NorizonTaskManager.exe"
Name: "{autodesktop}\Norizon Task Manager"; Filename: "{app}\NorizonTaskManager.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\NorizonTaskManager.exe"; Description: "{cm:LaunchProgram,Norizon Task Manager}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; What it keeps for the next time, such as the place of its window.
Type: files; Name: "{userappdata}\Norizon Task Manager\settings.txt"
Type: files; Name: "{userappdata}\Norizon Task Manager\startup history.txt"
Type: filesandordirs; Name: "{userappdata}\Norizon Task Manager\history"
Type: dirifempty; Name: "{userappdata}\Norizon Task Manager"
; The same from Task Radar, if the new version was never opened.
Type: files; Name: "{userappdata}\Task Radar\settings.txt"
Type: files; Name: "{userappdata}\Task Radar\startup history.txt"
Type: dirifempty; Name: "{userappdata}\Task Radar"

[Code]
function FindWindow(Kind, Title: String): HWND;
  external 'FindWindowW@user32.dll stdcall';

{ A new version closes the old one if it is open. Nothing in it can be lost. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Tries: Integer;
  Window: HWND;
begin
  Result := '';
  Tries := 0;
  while CheckForMutexes('TaskRadarIsOpen') do begin
    if Tries = 50 then begin
      Result := 'Norizon Task Manager is still open. Close it, and then try again.';
      Exit;
    end;
    { Every window of Noice is of the kind Noice. 16 is WM_CLOSE. }
    Window := FindWindow('Noice', 'Norizon Task Manager');
    if Window = 0 then
      Window := FindWindow('Noice', 'Task Radar');
    if Window <> 0 then
      PostMessage(Window, 16, 0, 0);
    Sleep(100);
    Tries := Tries + 1;
  end;
end;

function InitializeUninstall(): Boolean;
begin
  Result := True;
  while Result and CheckForMutexes('TaskRadarIsOpen') do
    Result := SuppressibleMsgBox('Norizon Task Manager is still open. Close it, then choose OK.', mbError, MB_OKCANCEL, IDCANCEL) = IDOK;
end;
