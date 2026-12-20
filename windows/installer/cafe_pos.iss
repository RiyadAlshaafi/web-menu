; Installer for the Windows cashier app, built by .github/workflows/windows-release.yml.
; Per-user install (no admin prompt), so the app can update itself silently.
;
; Customer data is never in the install folder: offline sales, the saved menu and the cafe-slot
; link live in %APPDATA%\com.example\menu_web_v1, which this installer never touches (and the
; uninstaller leaves in place). Do not change AppId, or Windows treats it as a different app.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
; Where setup checks the password (the dev screen password, via public.check_dev_access).
; The publishable key is public; the release workflow passes the repo's values.
#ifndef SupabaseUrl
  #define SupabaseUrl "https://kzafgozkgvcflcizuemr.supabase.co"
#endif
#ifndef SupabaseKey
  #define SupabaseKey "sb_publishable_CWfwwYkp5D8nc_U0x3mjjg_YiYKg0Tj"
#endif

[Setup]
AppId={{6B0F3B5E-2C7A-4E61-9C1B-8E5A2D4F7C31}
AppName=Cafe POS
AppVersion={#AppVersion}
AppPublisher=Cafe POS
DefaultDirName={localappdata}\Programs\CafePOS
DefaultGroupName=Cafe POS
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
OutputDir=..\..\build\installer
OutputBaseFilename=CafePOS-setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
RestartApplications=no
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\menu_web_v1.exe
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Cafe POS"; Filename: "{app}\menu_web_v1.exe"
Name: "{userdesktop}\Cafe POS"; Filename: "{app}\menu_web_v1.exe"

[Run]
; Starts the app again after a silent update, and after a first install.
Filename: "{app}\menu_web_v1.exe"; Flags: nowait

[UninstallDelete]
Type: files; Name: "{app}\features.json"
Type: files; Name: "{app}\admin_reset.json"

[Code]
// Pages: update choice (only when Cafe POS is already installed) -> password (checked online) ->
// Online/Offline -> server (online, only when extra servers exist) -> cafe slot (online only) ->
// admin reset (offline only) -> feature checkboxes. Server 1 is the built-in project; extra ones are
// rows in public.servers on it (read via list_servers), so adding a server needs no new build.
// Updating with "keep settings" on a till that was set up (it has features.json) asks no password and
// skips the rest like a silent update: nothing rewritten. Without features.json the app would turn every
// feature on, so there the password is still asked. The answers are written to {app}\features.json, which
// lib/features/app_feature.dart reads. Keys must match AppFeature.key. Silent updates show no pages,
// leave features.json as it is, and refuse to run where there is none (see PrepareToInstall).
// The admin reset writes {app}\admin_reset.json, a one-time ticket signed by the server
// (supabase/functions/admin-reset-ticket, after the seller password check) that
// lib/data/admin_reset.dart checks when the app starts, so a forgotten offline admin password can
// be replaced without internet on the till. Setup holds no key: it can't make a ticket itself.
// The setup lists big features, then small ones. Standard features are always on and not listed.
const
  FeatureCount = 20;
  BigCount = 10;
  StandardKeys = '"reports", "expenses", "payment_types"';
  SlotCount = 8;

var
  Installed: Boolean;
  UpdatePage: TInputOptionWizardPage;
  PasswordPage: TInputQueryWizardPage;
  ModePage: TInputOptionWizardPage;
  ServerPage: TInputOptionWizardPage;
  ServersLoaded: Boolean;
  ServerIds: array of Integer;
  ServerUrls: array of String;
  ServerKeys: array of String;
  SlotPage: TInputOptionWizardPage;
  RolePage: TInputOptionWizardPage;
  SlotNamesFor: Integer;
  ResetPage: TInputOptionWizardPage;
  ResetTicket: String;
  FeaturePage: TWizardPage;
  FeatureList: TNewCheckListBox;
  FeatureKeys: array of String;
  RowKeys: array of String;

function JsonText(Value: String): String;
begin
  StringChangeEx(Value, '\', '\\', True);
  StringChangeEx(Value, '"', '\"', True);
  Result := '"' + Value + '"';
end;

// The scheme and host of Url only, like the app's AppDatabase.supabaseUrl, so a configured
// address with a path (".../rest/v1") or a trailing slash still reaches the API.
function ServerOrigin(Url: String): String;
var
  Start, Slash: Integer;
  Rest: String;
begin
  Url := Trim(Url);
  Start := Pos('://', Url);
  if Start = 0 then
  begin
    Result := Url;
    Exit;
  end;
  Rest := Copy(Url, Start + 3, Length(Url));
  Slash := Pos('/', Rest);
  if Slash > 0 then Rest := Copy(Rest, 1, Slash - 1);
  Result := Copy(Url, 1, Start + 2) + Rest;
end;

// True only when the server says the password is the dev screen password.
// 5 wrong tries lock the check for 15 minutes (it then answers false).
function PasswordAccepted(Password: String; var Problem: String): Boolean;
var
  Http: Variant;
  Status: Integer;
  Answer: String;
begin
  Result := False;
  try
    Http := CreateOleObject('WinHttp.WinHttpRequest.5.1');
    Http.Open('POST', ServerOrigin('{#SupabaseUrl}') + '/rest/v1/rpc/check_dev_access', False);
    Http.SetTimeouts(10000, 10000, 15000, 15000);
    Http.SetRequestHeader('apikey', '{#SupabaseKey}');
    Http.SetRequestHeader('Content-Type', 'application/json');
    Http.Send('{"p_password": ' + JsonText(Password) + '}');
  except
    Problem := 'Could not reach the server. Connect this PC to the internet for the password check, then press Next again.';
    Exit;
  end;
  Status := Http.Status;
  Answer := Http.ResponseText;
  if Status <> 200 then
  begin
    Problem := 'The server could not check the password (error ' + IntToStr(Status) + '). Try again.';
    Exit;
  end;
  Result := Trim(Answer) = 'true';
  if not Result then
    Problem := 'Wrong password. After 5 wrong tries the check is locked for 15 minutes.';
end;

// Value of the text field Name in a compact JSON answer ('' when missing).
function JsonTextField(Json, Name: String): String;
var
  At: Integer;
begin
  Result := '';
  At := Pos('"' + Name + '":"', Json);
  if At = 0 then Exit;
  Json := Copy(Json, At + Length(Name) + 4, Length(Json));
  At := Pos('"', Json);
  if At > 0 then Result := Copy(Json, 1, At - 1);
end;

function FeaturesFile: String;
begin
  Result := AddBackslash(WizardDirValue) + 'features.json';
end;

function SavedFeatures: String;
var
  Text: AnsiString;
begin
  Result := '';
  if LoadStringFromFile(FeaturesFile, Text) then Result := String(Text);
end;

// Value of the number field Name in a compact JSON answer ("name":12 or "name": 12; 0 when missing).
function JsonNumberField(Json, Name: String): Integer;
var
  At, I: Integer;
  Digits: String;
begin
  Result := 0;
  At := Pos('"' + Name + '":', Json);
  if At = 0 then Exit;
  Digits := '';
  for I := At + Length(Name) + 3 to Length(Json) do
    if (Json[I] >= '0') and (Json[I] <= '9') then Digits := Digits + Json[I]
    else if (Json[I] <> ' ') or (Digits <> '') then Break;
  Result := StrToIntDef(Digits, 0);
end;

// Index in ServerIds of the server picked on the server page (0 = built-in server 1).
function ChosenServer: Integer;
begin
  Result := ServerPage.SelectedValueIndex;
  if (Result < 0) or (Result >= GetArrayLength(ServerIds)) then Result := 0;
end;

function ServerUrl: String;
begin
  if GetArrayLength(ServerUrls) = 0 then Result := ServerOrigin('{#SupabaseUrl}')
  else Result := ServerUrls[ChosenServer];
end;

function ServerKey: String;
begin
  if GetArrayLength(ServerKeys) = 0 then Result := '{#SupabaseKey}'
  else Result := ServerKeys[ChosenServer];
end;

// The server saved by an earlier setup ("server": 2), or 1.
function SavedServer: Integer;
begin
  Result := JsonNumberField(SavedFeatures, 'server');
  if Result < 2 then Result := 1;
end;

procedure AddServer(Id: Integer; Name, Url, Key: String);
var
  N: Integer;
begin
  N := GetArrayLength(ServerIds);
  SetArrayLength(ServerIds, N + 1);
  SetArrayLength(ServerUrls, N + 1);
  SetArrayLength(ServerKeys, N + 1);
  ServerIds[N] := Id;
  ServerUrls[N] := Url;
  ServerKeys[N] := Key;
  ServerPage.Add('Server ' + IntToStr(Id) + ' - ' + Name);
end;

// Server 1 is built in; extra servers come from public.list_servers on it. When that list can't be
// read, only server 1 is offered.
procedure LoadServers;
var
  Http: Variant;
  Answer, Row: String;
  At, Id, I: Integer;
begin
  if ServersLoaded then Exit;
  ServersLoaded := True;
  AddServer(1, 'main', ServerOrigin('{#SupabaseUrl}'), '{#SupabaseKey}');
  try
    Http := CreateOleObject('WinHttp.WinHttpRequest.5.1');
    Http.Open('POST', ServerOrigin('{#SupabaseUrl}') + '/rest/v1/rpc/list_servers', False);
    Http.SetTimeouts(5000, 5000, 8000, 8000);
    Http.SetRequestHeader('apikey', '{#SupabaseKey}');
    Http.SetRequestHeader('Content-Type', 'application/json');
    Http.Send('{}');
    if Http.Status = 200 then Answer := Http.ResponseText else Answer := '';
  except
    Answer := '';
  end;
  // A compact JSON list of flat objects: take each {...} in turn.
  At := Pos('{', Answer);
  while At > 0 do
  begin
    Answer := Copy(Answer, At + 1, Length(Answer));
    At := Pos('}', Answer);
    if At = 0 then Break;
    Row := Copy(Answer, 1, At - 1);
    Answer := Copy(Answer, At + 1, Length(Answer));
    Id := JsonNumberField(Row, 'id');
    if (Id >= 2) and (JsonTextField(Row, 'url') <> '') and (JsonTextField(Row, 'publishable_key') <> '') then
      AddServer(Id, JsonTextField(Row, 'name'), JsonTextField(Row, 'url'), JsonTextField(Row, 'publishable_key'));
    At := Pos('{', Answer);
  end;
  ServerPage.SelectedValueIndex := 0;
  for I := 0 to GetArrayLength(ServerIds) - 1 do
    if ServerIds[I] = SavedServer then ServerPage.SelectedValueIndex := I;
end;

// "Slot 3 - Cafe name (in use)" from public.restaurant_for_slot; just "Slot 3" when the server can't say.
function SlotLabel(Slot: Integer): String;
var
  Http: Variant;
  Answer, Name: String;
begin
  Result := 'Slot ' + IntToStr(Slot);
  try
    Http := CreateOleObject('WinHttp.WinHttpRequest.5.1');
    Http.Open('POST', ServerUrl + '/rest/v1/rpc/restaurant_for_slot', False);
    Http.SetTimeouts(5000, 5000, 8000, 8000);
    Http.SetRequestHeader('apikey', ServerKey);
    Http.SetRequestHeader('Content-Type', 'application/json');
    Http.Send('{"p_slot": ' + IntToStr(Slot) + '}');
    if Http.Status <> 200 then Exit;
    Answer := Http.ResponseText;
  except
    Exit;
  end;
  Name := Trim(JsonTextField(Answer, 'name'));
  if Pos('"active":true', Answer) > 0 then
  begin
    if Name = '' then Name := 'unnamed cafe';
    Result := Result + ' - ' + Name + ' (in use)';
  end
  else
    Result := Result + ' - empty';
end;

// Names come from the chosen server. Picking another server clears the slot: slot 3 there is
// a different cafe.
procedure LoadSlotNames;
var
  I: Integer;
begin
  if SlotNamesFor = ChosenServer + 1 then Exit;
  for I := 0 to SlotCount - 1 do
  begin
    if SlotNamesFor <> 0 then SlotPage.Values[I] := False;
    SlotPage.CheckListBox.ItemCaption[I] := SlotLabel(I + 1);
  end;
  SlotNamesFor := ChosenServer + 1;
end;

function FeatureLabel(Key: String): String;
begin
  case Key of
    'stock': Result := 'Stock (count what is left; sold out at 0)';
    'discounts': Result := 'Discounts';
    'tables': Result := 'Tables & live alerts (open a table, add dishes, settle the bill)';
    'qr_ordering': Result := 'QR & web ordering (guests order from their phones; needs Tables)';
    'waiter_phones': Result := 'Waiter app (phones send table orders over Wi-Fi; needs Tables)';
    'kitchen_printer': Result := 'Printers & kitchens (a kitchen ticket for each order)';
    'dish_choices': Result := 'Ingredients & toppings (remove ingredients, add toppings)';
    'branding': Result := 'Appearance & theme colours';
    'languages': Result := 'Two languages (English and Arabic)';
    'location_check': Result := 'Ordering online (guest location check; needs QR ordering)';
    'takeout_layout': Result := 'Takeout screen (2 designs)';
    'menu_design': Result := 'Menu design (how guests see the menu; needs QR ordering)';
    'receipt_editor': Result := 'Receipts & printouts';
    'cost_calculator': Result := 'Cost Calculator (material prices and dish costs, owner only)';
    'material_stock': Result := 'Material stock (sales use up recipe materials; needs Cost Calculator)';
    'presto': Result := 'Presto delivery (its own prices and commission)';
    'move_tables': Result := 'Merge & move tables (needs Tables)';
    'dish_toggle': Result := 'Cashier dishes on/off';
    'service_charge': Result := 'Service charge on dine-in bills (needs Tables)';
    'cash_drawer': Result := 'Cash drawer (opens after each cash sale)';
  else
    Result := Key;
  end;
end;

// Must match AppFeature.worksOffline.
function WorksOffline(Key: String): Boolean;
begin
  Result := (Key <> 'qr_ordering') and (Key <> 'location_check') and (Key <> 'menu_design');
end;

// Must match AppFeature.requires.
function RequiredKey(Key: String): String;
begin
  case Key of
    'qr_ordering': Result := 'tables';
    'location_check': Result := 'qr_ordering';
    'menu_design': Result := 'qr_ordering';
    'waiter_phones': Result := 'tables';
    'move_tables': Result := 'tables';
    'service_charge': Result := 'tables';
    'material_stock': Result := 'cost_calculator';
  else
    Result := '';
  end;
end;


// A till an earlier setup finished (its choices are saved). Only such a till updates with no password.
function SetUpTill: Boolean;
begin
  Result := FileExists(FeaturesFile);
end;

// An update that keeps this till's mode, slot and features. A till with no saved choices goes
// through the full setup once. On a set-up till the first page asks: keep everything (the
// default, and always for silent updates), or set up again, which shows every page with the
// saved choices filled in, including the offline admin PIN reset.
function KeepSettings: Boolean;
begin
  Result := Installed and SetUpTill and (WizardSilent or (UpdatePage.SelectedValueIndex = 0));
end;

function OfflineChosen: Boolean;
begin
  Result := ModePage.SelectedValueIndex = 1;
end;

// The slot saved by an earlier setup ("slot": 3), or 0.
function SavedSlot: Integer;
var
  Saved: String;
  At: Integer;
begin
  Result := 0;
  Saved := SavedFeatures;
  At := Pos('"slot": ', Saved);
  if At > 0 then Result := StrToIntDef(Copy(Saved, At + 8, 1), 0);
  if (Result < 1) or (Result > SlotCount) then Result := 0;
end;

function ResetFile: String;
begin
  Result := AddBackslash(WizardDirValue) + 'admin_reset.json';
end;

// Random id of one ticket; the app saves it once used, so a copied ticket works only once.
function NewNonce: String;
var
  I: Integer;
  Seed: String;
begin
  Seed := GetDateTimeString('yyyymmddhhnnsszzz', '-', ':');
  for I := 1 to 8 do
    Seed := Seed + '-' + IntToStr(Random(2147483647));
  Result := Lowercase(GetSHA256OfString(Seed));
end;

// Asks the server to sign a ticket (valid 24 hours); the seller password is checked again there.
// The answer is saved as it is: {"nonce":"...","issued":"...","sig":"..."}.
function FetchResetTicket(var Ticket: String; var Problem: String): Boolean;
var
  Http: Variant;
  Status: Integer;
  Answer: String;
begin
  Result := False;
  Ticket := '';
  try
    Http := CreateOleObject('WinHttp.WinHttpRequest.5.1');
    Http.Open('POST', ServerOrigin('{#SupabaseUrl}') + '/functions/v1/admin-reset-ticket', False);
    Http.SetTimeouts(10000, 10000, 15000, 15000);
    Http.SetRequestHeader('apikey', '{#SupabaseKey}');
    Http.SetRequestHeader('Content-Type', 'application/json');
    Http.Send('{"password": ' + JsonText(PasswordPage.Values[0]) + ', "nonce": "' + NewNonce + '"}');
  except
    Problem := 'Could not reach the server for the admin password reset. Check the internet, then press Next again.';
    Exit;
  end;
  Status := Http.Status;
  Answer := Http.ResponseText;
  if Status = 403 then
  begin
    Problem := 'The server refused the setup password. Go back and enter it again.';
    Exit;
  end;
  if (Status <> 200) or (Pos('"sig":"', Answer) = 0) then
  begin
    Problem := 'The server could not make the admin password reset (error ' + IntToStr(Status) + '). Try again.';
    Exit;
  end;
  Ticket := Trim(Answer);
  Result := True;
end;

function ResetChosen: Boolean;
begin
  Result := OfflineChosen and ResetPage.Values[0];
end;

// Must match AppFeature.addedLater.
function AddedLater(Key: String): Boolean;
begin
  Result := (Key = 'stock') or (Key = 'kitchen_printer') or (Key = 'dish_choices') or (Key = 'waiter_phones') or
    (Key = 'cash_drawer') or (Key = 'move_tables') or (Key = 'service_charge') or (Key = 'languages') or
    (Key = 'takeout_layout') or (Key = 'menu_design') or (Key = 'receipt_editor') or (Key = 'cost_calculator') or
    (Key = 'presto') or (Key = 'material_stock');
end;

// Ticked when there is no saved choice yet, otherwise as saved. Only the "features" part counts as
// ticked ("listed" names every box shown, ticked or not). A box an older setup never showed (not in
// "listed") starts ticked, like the app treats it.
function StartsTicked(Key, Saved: String): Boolean;
var
  At: Integer;
  Ticked, Listed: String;
begin
  At := Pos('"listed"', Saved);
  if At > 0 then
  begin
    Ticked := Copy(Saved, 1, At - 1);
    Listed := Copy(Saved, At, Length(Saved));
  end
  else
  begin
    Ticked := Saved;
    Listed := '';
  end;
  Result := (Saved = '') or (Pos('"' + Key + '"', Ticked) > 0) or
    (AddedLater(Key) and (Pos('"' + Key + '"', Listed) = 0));
end;

// Two headed groups; a group row is not a feature, so its key is ''.
procedure AddGroupRow(Caption: String);
var
  Row: Integer;
begin
  Row := FeatureList.AddGroup(Caption, '', 0, nil);
  SetArrayLength(RowKeys, Row + 1);
  RowKeys[Row] := '';
end;

procedure FillFeatureList;
var
  I, Row: Integer;
  Key, Saved: String;
  Offline: Boolean;
begin
  Saved := SavedFeatures;
  Offline := OfflineChosen;
  FeatureList.Items.Clear;
  SetArrayLength(RowKeys, 0);
  for I := 0 to FeatureCount - 1 do
  begin
    if I = 0 then AddGroupRow('Big features');
    if I = BigCount then AddGroupRow('Small features');
    Key := FeatureKeys[I];
    if Offline and not WorksOffline(Key) then Continue;
    if not Offline then
    begin
      if (RolePage.SelectedValueIndex = 1) and (Key = 'menu_design') then Continue;
      if (RolePage.SelectedValueIndex = 0) and ((Key = 'cash_drawer') or (Key = 'move_tables')) then Continue;
    end;
    Row := FeatureList.AddCheckBox(FeatureLabel(Key), '', 1, StartsTicked(Key, Saved), True, False, False, nil);
    SetArrayLength(RowKeys, Row + 1);
    RowKeys[Row] := Key;
  end;
end;

function RowTicked(Key: String): Boolean;
var
  Row: Integer;
begin
  Result := False;
  for Row := 0 to GetArrayLength(RowKeys) - 1 do
    if RowKeys[Row] = Key then
    begin
      Result := FeatureList.Checked[Row];
      Exit;
    end;
end;

// A feature counts only when everything it needs is ticked too.
function KeyOn(Key: String): Boolean;
begin
  Result := RowTicked(Key) and ((RequiredKey(Key) = '') or KeyOn(RequiredKey(Key)));
end;

// "listed" names every box this setup showed, so the app knows an unticked one is off.
function FeaturesJson: String;
var
  I, Row: Integer;
  Mode, List, Listed: String;
begin
  if OfflineChosen then Mode := 'offline' else Mode := 'online';
  List := StandardKeys;
  for I := 0 to FeatureCount - 1 do
    if KeyOn(FeatureKeys[I]) then
    begin
      if List <> '' then List := List + ', ';
      List := List + '"' + FeatureKeys[I] + '"';
    end;
  Listed := '';
  for Row := 0 to GetArrayLength(RowKeys) - 1 do
    if RowKeys[Row] <> '' then
    begin
      if Listed <> '' then Listed := Listed + ', ';
      Listed := Listed + '"' + RowKeys[Row] + '"';
    end;
  Result := '{"mode": "' + Mode + '", "features": [' + List + '], "listed": [' + Listed + ']';
  if not OfflineChosen then
    case RolePage.SelectedValueIndex of
      0: Result := Result + ', "device_role":"owner"';
      1: Result := Result + ', "device_role":"cashier"';
      2: Result := Result + ', "device_role":"both"';
    end;
  if not OfflineChosen and (SlotPage.SelectedValueIndex >= 0) then
    Result := Result + ', "slot": ' + IntToStr(SlotPage.SelectedValueIndex + 1);
  if not OfflineChosen and (ChosenServer > 0) then
    Result := Result + ', "server": ' + IntToStr(ServerIds[ChosenServer]) +
      ', "server_url": ' + JsonText(ServerUrls[ChosenServer]) +
      ', "server_key": ' + JsonText(ServerKeys[ChosenServer]);
  Result := Result + '}';
end;

procedure InitializeWizard;
var
  I: Integer;
begin
  SetArrayLength(FeatureKeys, FeatureCount);
  FeatureKeys[0] := 'stock';
  FeatureKeys[1] := 'discounts';
  FeatureKeys[2] := 'tables';
  FeatureKeys[3] := 'qr_ordering';
  FeatureKeys[4] := 'waiter_phones';
  FeatureKeys[5] := 'kitchen_printer';
  FeatureKeys[6] := 'dish_choices';
  FeatureKeys[7] := 'cost_calculator';
  FeatureKeys[8] := 'material_stock';
  FeatureKeys[9] := 'presto';
  FeatureKeys[10] := 'branding';
  FeatureKeys[11] := 'languages';
  FeatureKeys[12] := 'location_check';
  FeatureKeys[13] := 'takeout_layout';
  FeatureKeys[14] := 'menu_design';
  FeatureKeys[15] := 'receipt_editor';
  FeatureKeys[16] := 'move_tables';
  FeatureKeys[17] := 'dish_toggle';
  FeatureKeys[18] := 'service_charge';
  FeatureKeys[19] := 'cash_drawer';

  // Already installed when the exe is in the install folder, or when Windows has this app's
  // uninstall entry (a till installed to another folder, or whose exe was moved).
  Installed := FileExists(AddBackslash(WizardDirValue) + 'menu_web_v1.exe') or
    RegKeyExists(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{6B0F3B5E-2C7A-4E61-9C1B-8E5A2D4F7C31}_is1') or
    RegKeyExists(HKLM, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{6B0F3B5E-2C7A-4E61-9C1B-8E5A2D4F7C31}_is1');
  UpdatePage := CreateInputOptionPage(wpWelcome, 'Update Cafe POS',
    'Cafe POS is already set up on this PC.',
    'Keep its settings, or set it up again to change features or reset the offline admin PIN. ' +
    'Sales, menu and staff are kept either way.',
    True, False);
  UpdatePage.Add('Update and keep all settings');
  UpdatePage.Add('Set up again (change features or reset the admin PIN)');
  UpdatePage.SelectedValueIndex := 0;

  PasswordPage := CreateInputQueryPage(UpdatePage.ID, 'Password',
    'Only the seller can install Cafe POS.',
    'Enter the setup password. This PC needs internet for this check only.');
  PasswordPage.Add('Password:', True);

  ModePage := CreateInputOptionPage(PasswordPage.ID, 'Online or offline',
    'How will this till be used?', 'Offline shows only the features that work without internet.',
    True, False);
  ModePage.Add('Online - every feature, guests can order by QR code');
  ModePage.Add('Offline - works with no internet at all; all data stays on this PC');
  if Pos('"offline"', SavedFeatures) > 0 then ModePage.SelectedValueIndex := 1
  else ModePage.SelectedValueIndex := 0;

  ServerPage := CreateInputOptionPage(ModePage.ID, 'Server',
    'Which server is this cafe on?',
    'Each server holds up to 8 cafes. Pick the one where this cafe''s slot is.',
    True, False);

  SlotPage := CreateInputOptionPage(ServerPage.ID, 'Cafe slot',
    'Which cafe is this till for?',
    'Pick the cafe slot this till belongs to. Its sales and menu come from that cafe.',
    True, False);
  for I := 1 to SlotCount do
    SlotPage.Add('Slot ' + IntToStr(I));
  // No default: a wrong slot would show another cafe's data.
  if SavedSlot > 0 then SlotPage.SelectedValueIndex := SavedSlot - 1;
  SlotNamesFor := 0;

  RolePage := CreateInputOptionPage(SlotPage.ID, 'Device role',
    'Who will use this computer?', 'Choose which sign-in screens are available on this device.',
    True, False);
  RolePage.Add('Owner only');
  RolePage.Add('Cashier only');
  RolePage.Add('Both (Owner and Cashier)');
  RolePage.SelectedValueIndex := -1;
  if SavedFeatures <> '' then
  begin
    case JsonTextField(SavedFeatures, 'device_role') of
      'owner': RolePage.SelectedValueIndex := 0;
      'cashier': RolePage.SelectedValueIndex := 1;
    else
      RolePage.SelectedValueIndex := 2;
    end;
  end;

  ResetPage := CreateInputOptionPage(RolePage.ID, 'Admin PIN',
    'Forgot the offline admin PIN?',
    'Tick this to let the cafe set a new admin PIN when Cafe POS opens. No internet is needed for it. ' +
    'Sales, menu, cashiers and settings are kept. The reset can be used once, within 24 hours.',
    False, False);
  ResetPage.Add('Reset the offline admin PIN');

  FeaturePage := CreateCustomPage(ResetPage.ID, 'Features',
    'Tick the features this cafe gets. Always included: dashboard, menu catalog, sales and expenses logs, ' +
    'cafe info, cashier and staff access, payment types, admin password, expense categories and feedback.');
  FeatureList := TNewCheckListBox.Create(FeaturePage);
  FeatureList.Parent := FeaturePage.Surface;
  FeatureList.Width := FeaturePage.SurfaceWidth;
  FeatureList.Height := FeaturePage.SurfaceHeight;
end;

// The slot page is for online tills; the admin reset is for offline tills (online ones reset by email).
function ShouldSkipPage(PageID: Integer): Boolean;
begin
  if PageID = UpdatePage.ID then
    Result := not (Installed and SetUpTill)
  else if KeepSettings then
    Result := (PageID = PasswordPage.ID) or (PageID = ModePage.ID) or (PageID = ServerPage.ID) or
      (PageID = SlotPage.ID) or (PageID = RolePage.ID) or
      (PageID = ResetPage.ID) or (PageID = FeaturePage.ID)
  else
  begin
    // The server list is read once online is picked; with only server 1 the page is skipped.
    if (PageID = ServerPage.ID) and not OfflineChosen then LoadServers;
    Result := (((PageID = SlotPage.ID) or (PageID = RolePage.ID)) and OfflineChosen) or ((PageID = ResetPage.ID) and not OfflineChosen) or
      ((PageID = ServerPage.ID) and (OfflineChosen or (GetArrayLength(ServerIds) < 2)));
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = SlotPage.ID then LoadSlotNames;
  if CurPageID = FeaturePage.ID then FillFeatureList;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  Problem: String;
begin
  Result := True;
  if (CurPageID = SlotPage.ID) and (SlotPage.SelectedValueIndex < 0) then
  begin
    MsgBox('Pick the cafe slot for this till.', mbError, MB_OK);
    Result := False;
    Exit;
  end;
  if CurPageID = RolePage.ID then
  begin
    if RolePage.SelectedValueIndex < 0 then
    begin
      MsgBox('Choose who will use this computer.', mbError, MB_OK);
      Result := False;
    end
    else if (RolePage.SelectedValueIndex = 0) and (SavedFeatures <> '') and
      (JsonTextField(SavedFeatures, 'device_role') <> 'owner') then
      Result := MsgBox('Owner only removes cashier access on this computer. Have you closed all its shifts and uploaded its pending sales?',
        mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES;
    Exit;
  end;
  if (CurPageID = ResetPage.ID) and ResetPage.Values[0] then
  begin
    if not FetchResetTicket(ResetTicket, Problem) then
    begin
      MsgBox(Problem, mbError, MB_OK);
      Result := False;
    end;
    Exit;
  end;
  if CurPageID <> PasswordPage.ID then Exit;
  if Trim(PasswordPage.Values[0]) = '' then
  begin
    MsgBox('Enter the setup password.', mbError, MB_OK);
    Result := False;
    Exit;
  end;
  if not PasswordAccepted(PasswordPage.Values[0], Problem) then
  begin
    MsgBox(Problem, mbError, MB_OK);
    Result := False;
  end;
end;

// A silent run shows no password page, so it may only update a till an earlier setup finished.
// Without features.json the app would turn every feature on, so a silent run there installs nothing
// (exit code 7). The app it was updating closed itself first, so it is opened again.
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Result := '';
  if not WizardSilent or SetUpTill then Exit;
  if FileExists(AddBackslash(WizardDirValue) + 'menu_web_v1.exe') then
    Exec(AddBackslash(WizardDirValue) + 'menu_web_v1.exe', '', WizardDirValue, SW_SHOWNORMAL, ewNoWait, Code);
  Result := 'Cafe POS is not set up on this PC. Run the setup normally and enter the setup password.';
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep <> ssPostInstall) or WizardSilent or KeepSettings then Exit;
  if not SaveStringToFile(FeaturesFile, FeaturesJson, False) then
    MsgBox('Could not save the feature choices. Every feature will be on.', mbError, MB_OK);
  // A ticket left from an earlier run must not outlive a setup that did not ask for one.
  DeleteFile(ResetFile);
  if ResetChosen and (ResetTicket <> '') then
    if SaveStringToFile(ResetFile, ResetTicket, False) then
      MsgBox('Cafe POS will now open. Go to Admin sign-in and set the new admin password (within 24 hours).',
        mbInformation, MB_OK)
    else
      MsgBox('Could not save the admin password reset. Run the setup again.', mbError, MB_OK);
end;
