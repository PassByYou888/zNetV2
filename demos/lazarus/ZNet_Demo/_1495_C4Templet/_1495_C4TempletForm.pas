unit _1495_C4TempletForm;

{ 1495 - Cloud 4.0 application templet, rebuilt as a normal Lazarus window.

  The Delphi original was a six-tab tool whose pages were created in code; the
  pages clipped their own controls and nobody could read them. This version keeps
  the part that earns its place - the registry view and the generated templet -
  and drops the rest:

  * the class lists come straight from Z.Net.C4.C40_Registed, so the window never
    drifts from the library;
  * picking entries produces RegisterC40(...) calls, which is the real API that
    registers a service/client pair;
  * nothing is written except the file the user asks for, next to the exe.

  Note on string handling: no locale-aware comparison appears anywhere below.
  CompareStringW(LOCALE_USER_DEFAULT) fails with ERROR_INVALID_HANDLE inside an
  LCL process on this toolchain and FPC turns that into a modal "System error"
  dialog - see 06_known_library_defects.md in the porting knowledge base. Sorted
  TStringLists, IndexOf and SameText all reach that call, so uniqueness is
  checked with a plain byte-wise '=' scan instead. }

{$mode delphi}{$H+}

{ Without this the form streams in empty and the exe shows a blank window. }
{$R *.lfm}

interface

uses
  SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, CheckLst, ExtCtrls,
  Z.Core, Z.Net.C4, _1400_Kit;

type
  TFormC4Templet = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardApp: TPanel;
    FCardAppTitle: TLabel;
    FAppCap: TLabel;
    FEdApp: TEdit;
    FHostCap: TLabel;
    FEdHost: TEdit;
    FPortCap: TLabel;
    FEdPort: TEdit;
    FDepCap: TLabel;
    FEdDepend: TEdit;
    FBtnFill: TButton;
    FBtnClearSel: TButton;
    FCardLists: TPanel;
    FCardListsTitle: TLabel;
    FCliCap: TLabel;
    FSvcCap: TLabel;
    FListCli: TCheckListBox;
    FListSvc: TCheckListBox;
    FCardOut: TPanel;
    FCardOutTitle: TLabel;
    FOutMemo: TMemo;
    FBtnGen: TButton;
    FBtnSave: TButton;
    FGenNote: TLabel;
    FLogCard: TPanel;
    FLogTitle: TLabel;
    FLogMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    FTick: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnFillClick(Sender: TObject);
    procedure BtnClearSelClick(Sender: TObject);
    procedure BtnGenClick(Sender: TObject);
    procedure BtnSaveClick(Sender: TObject);
    procedure ListClickCheck(Sender: TObject);
    procedure TimerTick(Sender: TObject);
  private
    FLog: TLogPump;
    { The registry is a list of pointers owned by the library; these arrays only
      keep the addresses in the order the two columns show them. }
    FCli: array of PC40_RegistedData;
    FSvc: array of PC40_RegistedData;
    procedure LoadRegistry;
    procedure ApplyDefaults;
    procedure Say(const S: string);
    function EntryText(p: PC40_RegistedData): string;
    function FindEntry(const ATyp: string): PC40_RegistedData;
    function BuildTemplet: string;
    function PickedCount: Integer;
  public
    { Named for the scripted run: -click=FBtnGen,FBtnSave drives these. }
    property Picked: Integer read PickedCount;
  end;

var
  C4TempletForm: TFormC4Templet;

implementation

const
  { Rule 3/4 of the port: every file the exe opens lives next to the exe and is
    named after the exe. }
  CTempletSuffix = '_templet.pas';

function TypText(p: PC40_RegistedData): string;
begin
  { ServiceTyp is a TPascalString: FPC does not pick up the implicit conversion
    operator, so the native text has to be asked for explicitly. }
  Result := p^.ServiceTyp.Text;
end;

{ Byte-wise scan; deliberately not TStrings.IndexOf, which compares through the
  current locale and therefore walks into the broken CompareStringW path. }
function ExactIndex(AList: TStrings; const S: string): Integer;
begin
  for Result := 0 to AList.Count - 1 do
      if AList[Result] = S then
          Exit;
  Result := -1;
end;

procedure AddUnique(AList: TStrings; const S: string);
begin
  if (S <> '') and (ExactIndex(AList, S) < 0) then
      AList.Add(S);
end;

{ One line per entry: service type, class, unit. The type is what RegisterC40
  takes, so showing it first is what makes the list usable. }
function TFormC4Templet.EntryText(p: PC40_RegistedData): string;
begin
  if p^.ServiceClass <> nil then
      Result := Format('%s  ·  %s  ·  %s.pas',
      [TypText(p), p^.ServiceClass.ClassName, p^.ServiceClass.UnitName])
  else if p^.ClientClass <> nil then
      Result := Format('%s  ·  %s  ·  %s.pas',
      [TypText(p), p^.ClientClass.ClassName, p^.ClientClass.UnitName])
  else
      Result := TypText(p);
end;

procedure TFormC4Templet.LoadRegistry;
var
  i: Integer;
  p: PC40_RegistedData;
begin
  SetLength(FCli, 0);
  SetLength(FSvc, 0);
  for i := 0 to Z.Net.C4.C40_Registed.Count - 1 do
    begin
      p := Z.Net.C4.C40_Registed[i];
      if p = nil then
          Continue;
      if p^.ClientClass <> nil then
        begin
          SetLength(FCli, Length(FCli) + 1);
          FCli[High(FCli)] := p;
        end;
      if p^.ServiceClass <> nil then
        begin
          SetLength(FSvc, Length(FSvc) + 1);
          FSvc[High(FSvc)] := p;
        end;
    end;

  FListCli.Items.BeginUpdate;
  try
    FListCli.Items.Clear;
    for i := 0 to High(FCli) do
        FListCli.Items.Add(EntryText(FCli[i]));
  finally
    FListCli.Items.EndUpdate;
  end;

  FListSvc.Items.BeginUpdate;
  try
    FListSvc.Items.Clear;
    for i := 0 to High(FSvc) do
        FListSvc.Items.Add(EntryText(FSvc[i]));
  finally
    FListSvc.Items.EndUpdate;
  end;

  Say(Format('注册表里 %d 项：客户端类 %d 个，服务端类 %d 个',
    [Z.Net.C4.C40_Registed.Count, Length(FCli), Length(FSvc)]));
end;

procedure TFormC4Templet.ApplyDefaults;
var
  i: Integer;
begin
  FEdApp.Text := 'DemoApp';
  FEdHost.Text := '127.0.0.1';
  FEdPort.Text := '10100';
  FEdDepend.Text := 'DP';

  { The dispatch pair is the one every C4 application needs, so it is ticked on a
    fresh window; everything else stays the user's choice. The type sits at the
    head of the row text, so a two-character prefix test is enough. }
  for i := 0 to FListCli.Count - 1 do
      FListCli.Checked[i] := Copy(FListCli.Items[i], 1, 2) = 'DP';
  for i := 0 to FListSvc.Count - 1 do
      FListSvc.Checked[i] := Copy(FListSvc.Items[i], 1, 2) = 'DP';
end;

procedure TFormC4Templet.Say(const S: string);
begin
  if FLog <> nil then
      FLog.Post(S);
end;

function TFormC4Templet.PickedCount: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FListCli.Count - 1 do
      if FListCli.Checked[i] then
          Inc(Result);
  for i := 0 to FListSvc.Count - 1 do
      if FListSvc.Checked[i] then
          Inc(Result);
end;

{ A type can be registered with both halves, or only one of them. Prefer the
  complete entry, because that is the pair RegisterC40 is meant to receive. }
function TFormC4Templet.FindEntry(const ATyp: string): PC40_RegistedData;
var
  i: Integer;
  p: PC40_RegistedData;
begin
  Result := nil;
  for i := 0 to Z.Net.C4.C40_Registed.Count - 1 do
    begin
      p := Z.Net.C4.C40_Registed[i];
      if (p <> nil) and (TypText(p) = ATyp) then
        begin
          if (p^.ServiceClass <> nil) and (p^.ClientClass <> nil) then
              Exit(p);
          if Result = nil then
              Result := p;
        end;
    end;
end;

function TFormC4Templet.BuildTemplet: string;
var
  sl, typs, units_: TStringList;
  i: Integer;
  p: PC40_RegistedData;
  s, line, svcName, cliName: string;
begin
  sl := TStringList.Create;
  typs := TStringList.Create;
  units_ := TStringList.Create;
  try
    for i := 0 to FListCli.Count - 1 do
        if FListCli.Checked[i] then
            AddUnique(typs, TypText(FCli[i]));
    for i := 0 to FListSvc.Count - 1 do
        if FListSvc.Checked[i] then
            AddUnique(typs, TypText(FSvc[i]));

    sl.Add('{ C4 application templet - generated by _1495_C4Templet }');
    sl.Add('{ application : ' + FEdApp.Text + ' }');
    sl.Add('{ endpoint    : ' + FEdHost.Text + ':' + FEdPort.Text + ' }');
    sl.Add('{ depend on   : ' + FEdDepend.Text + ' }');
    sl.Add('{ picked      : ' + IntToStr(PickedCount) + ' registry row(s), ' +
      IntToStr(typs.Count) + ' service type(s) }');
    sl.Add('{ ' + StringOfChar('-', 62) + ' }');
    sl.Add('{ RegisterC40 pairs a service type with its server and client class.');
    sl.Add('  Call it once per line below, before any tunnel is opened. }');
    sl.Add('');

    { Collect the units of the picked classes first: the uses line sits above the
      calls and has to name them. }
    for i := 0 to typs.Count - 1 do
      begin
        p := FindEntry(typs[i]);
        if p = nil then
            Continue;
        if p^.ServiceClass <> nil then
            AddUnique(units_, p^.ServiceClass.UnitName);
        if p^.ClientClass <> nil then
            AddUnique(units_, p^.ClientClass.UnitName);
      end;

    s := '  Z.Core, Z.Net.C4';
    for i := 0 to units_.Count - 1 do
        if (units_[i] <> 'Z.Core') and (units_[i] <> 'Z.Net.C4') then
            s := s + ', ' + units_[i];
    sl.Add('uses');
    sl.Add(s + ';');
    sl.Add('');
    sl.Add('begin');

    for i := 0 to typs.Count - 1 do
      begin
        p := FindEntry(typs[i]);
        if p = nil then
          begin
            sl.Add('  { ' + typs[i] + ' is no longer in the registry }');
            Continue;
          end;
        if p^.ServiceClass <> nil then
            svcName := p^.ServiceClass.ClassName
        else
            svcName := 'nil';
        if p^.ClientClass <> nil then
            cliName := p^.ClientClass.ClassName
        else
            cliName := 'nil';
        line := '  RegisterC40(''' + typs[i] + ''', ' + svcName + ', ' +
          cliName + ');';
        sl.Add(line);
      end;

    sl.Add('end.');
    Result := sl.Text;
  finally
    sl.Free;
    typs.Free;
    units_.Free;
  end;
end;

procedure TFormC4Templet.BtnGenClick(Sender: TObject);
begin
  FOutMemo.Text := BuildTemplet;
  FBadge.Caption := Format('已勾 %d 行', [PickedCount]);
  Say(Format('生成完成：勾 %d 行，产出 %d 行文本',
    [PickedCount, FOutMemo.Lines.Count]));
  if PickedCount = 0 then
      Say('一行都没勾：模板里只有注释头，勾几行再点「生成」');
  FStatusLeft.Caption := '已生成，点「保存到文件」落到 exe 同目录';
end;

procedure TFormC4Templet.BtnSaveClick(Sender: TObject);
var
  fn: string;
begin
  if FOutMemo.Text = '' then
      BtnGenClick(nil);
  fn := ExeSideFile(CTempletSuffix);
  try
    FOutMemo.Lines.SaveToFile(fn);
    Say('已保存：' + ExtractFileName(fn));
    FStatusLeft.Caption := '已保存到 ' + ExtractFileName(fn);
  except
    on E: Exception do
      begin
        Say('保存失败：' + E.Message);
        FStatusLeft.Caption := '保存失败：' + E.Message;
      end;
  end;
end;

procedure TFormC4Templet.BtnFillClick(Sender: TObject);
begin
  ApplyDefaults;
  Say('参数与勾选已回到默认：DP 那一对');
end;

procedure TFormC4Templet.BtnClearSelClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to FListCli.Count - 1 do
      FListCli.Checked[i] := False;
  for i := 0 to FListSvc.Count - 1 do
      FListSvc.Checked[i] := False;
  FBadge.Caption := '已勾 0 行';
  Say('勾选已清空');
end;

procedure TFormC4Templet.ListClickCheck(Sender: TObject);
begin
  FBadge.Caption := Format('已勾 %d 行', [PickedCount]);
end;

procedure TFormC4Templet.TimerTick(Sender: TObject);
begin
  if FLog <> nil then
      FLog.Drain;
  FStatusRight.Caption := FmtClock;
end;

procedure TFormC4Templet.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FLog.FileName := ExeSideFile('_run.log');
  Say('C4 应用模板生成器就绪；类清单来自 C40_Registed，只读');
  LoadRegistry;
  ApplyDefaults;
  FBadge.Caption := Format('已勾 %d 行', [PickedCount]);
  { A window that opens with an empty output pane looks broken; generate the
    default templet so the first screenshot already shows the product. }
  FOutMemo.Text := BuildTemplet;
  FStatusLeft.Caption := '点「生成」刷新模板，点「保存到文件」写到 exe 同目录';
end;

procedure TFormC4Templet.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FLog);
end;

end.
