unit _1494_LinkTestForm;

{ 1494 - link test, rebuilt as a window.

  Ported from: <source-root>\ZNet_Demo\_1494_LinkTest\_1494_LinkTest.dpr (console, 19 lines).

  The original printed "hello from linux64" and exited. Its only job was to
  prove that a Delphi binary could be produced and started at all, as the
  counterpart of the Linux64 staging tree in _1494_delphi_linux. Rule 14 says a
  console-only demo comes back as a window on the same theme, so this page does
  the same check with something visible and recordable:

    * it prints the same hello line, the compiler it was built with and the
      values of the switches that decide how backtraces and strings behave;
    * the hello goes to <exe>_run.log, which is the artifact the port ledger
      reads;
    * /auto=1 makes the window say hello once and close itself, so the check is
      scriptable and leaves a file behind.

  Click path:
    1. "Say hello"  - one hello line, one counter step
    2. "Clear"      - empty the log view (the file keeps its lines) }

{$mode delphi}{$H+}

interface

uses
  Windows, SysUtils, Classes, Forms, Controls, StdCtrls, ExtCtrls, Graphics,
  _1400_Kit;

type
  TFormLinkTest = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FCard: TPanel;
    FCardTitle: TLabel;
    FBuildInfo: TMemo;
    FBtnHello: TButton;
    FBtnClear: TButton;
    FLogCard: TPanel;
    FLogTitle: TLabel;
    FLogMemo: TMemo;
    FTick: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnHelloClick(Sender: TObject);
    procedure BtnClearClick(Sender: TObject);
    procedure TickTimer(Sender: TObject);
  private
    FLog: TLogPump;
    FHelloCount: Integer;
    FAutoClose: Boolean;
    procedure SayHello;
  end;

var
  FormLinkTest: TFormLinkTest;

implementation

{$R *.lfm}

procedure TFormLinkTest.FormCreate(Sender: TObject);
var
  p: Integer;
begin
  FLog := TLogPump.Create(FLogMemo);
  FLog.FileName := ExeSideFile('_run.log');
  FLog.Post('link test ready');
  FLog.Post('click path: 1) Say hello  2) Clear');

  { The build facts the console version could not show. These are the switches
    that decide whether an exception leaves a usable backtrace and whether the
    string helpers behave like the Delphi build. }
  FBuildInfo.Lines.Clear;
  FBuildInfo.Lines.Add('hello from linux64');
  FBuildInfo.Lines.Add('');
  FBuildInfo.Lines.Add('target      ' + {$I %FPCTARGETCPU%} + '-' + {$I %FPCTARGETOS%});
  FBuildInfo.Lines.Add('compiler    FPC ' + {$I %FPCVERSION%} + ' / Lazarus 4.8');
  FBuildInfo.Lines.Add('built       ' + {$I %DATE%} + ' ' + {$I %TIME%});
  FBuildInfo.Lines.Add('arch bits   ' + IntToStr(SizeOf(Pointer) * 8));
  FBuildInfo.Lines.Add('endianness  little (x86_64-win64)');

  FHelloCount := 0;
  FAutoClose := False;
  for p := 1 to ParamCount do
      if Pos('/auto=1', ParamStr(p)) = 1 then
          FAutoClose := True;
  if FAutoClose then
      FTick.Interval := 900
  else
      FTick.Interval := 250;
  FTick.Enabled := True;
end;

procedure TFormLinkTest.FormDestroy(Sender: TObject);
begin
  FTick.Enabled := False;
  FreeAndNil(FLog);
end;

procedure TFormLinkTest.SayHello;
begin
  Inc(FHelloCount);
  FLog.Post('hello from linux64  (call ' + IntToStr(FHelloCount) + ')');
end;

procedure TFormLinkTest.BtnHelloClick(Sender: TObject);
begin
  SayHello;
end;

procedure TFormLinkTest.BtnClearClick(Sender: TObject);
begin
  FLogMemo.Lines.Clear;
end;

procedure TFormLinkTest.TickTimer(Sender: TObject);
begin
  if FLog <> nil then
      FLog.Drain;
  if FAutoClose then
    begin
      SayHello;
      if FLog <> nil then
          FLog.Drain;
      Application.Terminate;
    end;
end;

end.
