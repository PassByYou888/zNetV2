program _1157_CrossSocketHandleLeak;

{ Demo 1157 - handle regression: connect, hold, drop, repeat, and the bottoms of
  the handle saw tooth must land on the same baseline every cycle.

  Lazarus / FPC port of the Delphi VCL demo. Files it reads or writes live next
  to the .exe and carry its name. }

{$mode objfpc}{$H+}

{ On Unix the RTL needs a thread manager linked before anything else,
  otherwise the Z.Core compute pool aborts at unit init (error 232). }
uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, SysUtils, Classes, LCLProc,
  _CS_Kit,
  _1157_CrossSocketHandleLeakForm in '_1157_CrossSocketHandleLeakForm.pas' {FormHandleLeak};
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
  LPath := ExtractFilePath(ParamStr(0)) + '_1157_CrossSocketHandleLeak_exception.log';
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
  Application.Title := 'CrossSocket 1157 - Handle leak';
  LLogger := TExcLogger.Create;
  Application.OnException := @LLogger.Handle;
  Application.CreateForm(TFormHandleLeak, FormHandleLeak);
  Application.Run;
  LLogger.Free;
end.
