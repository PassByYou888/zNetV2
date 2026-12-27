program _1161_PortRefill;

{ Demo 1161 - port readback: Listen(host, 0), read the port the system picked,
  dial it back. Files it reads or writes live next to the .exe.

  Lazarus / FPC port of the Delphi VCL demo. }

{$mode objfpc}{$H+}

{ On Unix the RTL needs a thread manager linked before anything else,
  otherwise the Z.Core compute pool aborts at unit init (error 232). }
uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, SysUtils, LCLProc,
  _CS_Kit,
  _1161_PortRefillForm in '_1161_PortRefillForm.pas' {FormPortRefill};
{$R *.res}

type
  { FPC only accepts a method here, not a plain procedure. The handler also
    keeps an unattended run (-auto) from stopping on a modal box nobody can
    close: the failure lands in a log file with a backtrace instead. }
  TExcLogger = class
  public
    procedure Handle(Sender: TObject; E: Exception);
  end;

procedure TExcLogger.Handle(Sender: TObject; E: Exception);
var
  F: TextFile;
  LPath: string;
begin
  LPath := ExtractFilePath(ParamStr(0)) + '_1161_PortRefill_exception.log';
  AssignFile(F, LPath);
  try
    if FileExists(LPath) then
      Append(F)
    else
      Rewrite(F);
    WriteLn(F, FormatDateTime('hh:nn:ss.zzz', Now), '  ', E.ClassName, ': ', E.Message);
    DumpExceptionBackTrace(F);
    CloseFile(F);
  except
    { never let the logger itself hide the original failure }
  end;
end;

var
  LLogger: TExcLogger;
begin
  { Absorb the one guaranteed locale-comparison failure of FPC 3.2.2 + win32
    before anything else touches a string list. See _CS_Kit.CS_Init_Strings. }
  CS_Init_Strings;
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'CrossSocket 1161 - Port readback';
  LLogger := TExcLogger.Create;
  Application.OnException := @LLogger.Handle;
  Application.CreateForm(TFormPortRefill, FormPortRefill);
  Application.Run;
  LLogger.Free;
end.
