; KeyKey'in GitHub'daki Windows kurucusu (Inno Setup 6).
; resources/scripts/windows-paketle.ps1 çalıştırır:
;   ISCC /DAppVersion=1.15.0 /DSourceDir=<Release klasörü> /DOutputDir=<çıktı> keykey.iss
; Yönetici izni istemez; kullanıcının kendi klasörüne kurar. Kaldırıcı
; yalnızca kurulum klasörünü siler: kasa ve ayarlar (%APPDATA%\aaudraa\KeyKey)
; kalır, kullanıcı isterse kendisi siler.

#ifndef AppVersion
  #error AppVersion verilmedi
#endif
#ifndef SourceDir
  #error SourceDir verilmedi
#endif
#ifndef OutputDir
  #define OutputDir "."
#endif

[Setup]
; Kimlik sabit kalmalı: güncelleme kurulumu aynı kaydın üstüne yazar.
AppId={{6F0B8E4C-3C1A-4E5B-9D2A-7B1C4A8E2F31}
AppName=KeyKey
AppVersion={#AppVersion}
AppVerName=KeyKey {#AppVersion}
AppPublisher=aaudraa
AppPublisherURL=https://github.com/aaudraa/KeyKey
AppSupportURL=https://github.com/aaudraa/KeyKey/issues
AppUpdatesURL=https://github.com/aaudraa/KeyKey/releases
VersionInfoVersion={#AppVersion}
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\KeyKey
DisableProgramGroupPage=yes
DisableDirPage=auto
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.22000
; Açık KeyKey'i görür (main.cpp'deki tek örnek kilidi) ve kapatılmasını ister.
AppMutex=Local\KeyKey-io.github.aaudraa.keykey
CloseApplications=yes
UninstallDisplayIcon={app}\keykey.exe
UninstallDisplayName=KeyKey
SetupIconFile=..\runner\resources\app_icon.ico
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
OutputDir={#OutputDir}
OutputBaseFilename=KeyKey-{#AppVersion}-windows-x64-kurulum

[Languages]
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; Derleme artıkları (.exp, .lib) kurulmaz; yayın denetimi aynı listeye bakar.
Source: "{#SourceDir}\*"; DestDir: "{app}"; Excludes: "*.exp,*.lib,*.pdb"; Flags: ignoreversion recursesubdirs createallsubdirs

[Registry]
; "Windows açılınca başlat" bu değeri uygulamanın içinden yazar
; (desktop_api.cpp); kurucu yazmaz, kaldırırken siler.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "KeyKey"; Flags: uninsdeletevalue dontcreatekey
; Zen eklentisinin köprü kaydı: KeyKey her açılışta yazar (browser_pipe.cpp),
; kaldırırken silinir.
Root: HKCU; Subkey: "Software\Mozilla\NativeMessagingHosts\io.github.aaudraa.keykey"; ValueType: none; Flags: uninsdeletekey dontcreatekey

[UninstallDelete]
; Köprü kaydının gösterdiği JSON; kasa ve ayarlar aynı klasörün dışında
; kalır, silinmez.
Type: filesandordirs; Name: "{localappdata}\aaudraa\KeyKey\tarayici"

[Icons]
Name: "{autoprograms}\KeyKey"; Filename: "{app}\keykey.exe"
Name: "{autodesktop}\KeyKey"; Filename: "{app}\keykey.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\keykey.exe"; Description: "{cm:LaunchProgram,KeyKey}"; Flags: nowait postinstall skipifsilent
; Uygulamanın içinden güncelleme (/relaunch): sessiz kurulum bitince KeyKey
; yeniden açılır.
Filename: "{app}\keykey.exe"; Flags: nowait; Check: IsRelaunch

[Code]
const
  InstanceMutex = 'Local\KeyKey-io.github.aaudraa.keykey';

function IsRelaunch: Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if CompareText(ParamStr(I), '/relaunch') = 0 then
      Result := True;
end;

// Uygulamanın içinden güncellemede KeyKey kurucuyu başlatıp hemen çıkar;
// çıkması birkaç saniye sürebilir. Sessiz kurulum 10 saniye bekler, KeyKey
// hâlâ açıksa kurmadan çıkar (sessizde soru sorulamaz).
function InitializeSetup: Boolean;
var
  Waited: Integer;
begin
  Result := True;
  if not WizardSilent then
    Exit;
  Waited := 0;
  while CheckForMutexes(InstanceMutex) and (Waited < 10000) do
  begin
    Sleep(250);
    Waited := Waited + 250;
  end;
  if CheckForMutexes(InstanceMutex) then
  begin
    Log('KeyKey is still running; silent setup skipped.');
    Result := False;
  end;
end;
