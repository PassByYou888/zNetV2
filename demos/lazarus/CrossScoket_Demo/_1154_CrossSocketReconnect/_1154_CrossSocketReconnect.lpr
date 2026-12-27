program _1154_CrossSocketReconnect;

{ Demo 1154 - reconnect: the server drops on purpose, the client climbs back,
  and the panel shows the wobble around the target plus the reconnect count.

  Lazarus / FPC port of the Delphi VCL demo. Files it reads or writes live next
  to the .exe and carry its name. }

{$mode objfpc}{$H+}

{ On Unix the RTL needs a thread manager linked before anything else,
  otherwise the Z.Core compute pool aborts at unit init (error 232). }
uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, SysUtils, Classes, LCLProc,
  _CS_Kit,
  _1154_CrossSocketReconnectForm in '_1154_CrossSocketReconnectForm.pas' {FormReconnect};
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
  LPath := ExtractFilePath(ParamStr(0)) + '_1154_CrossSocketReconnect_exception.log';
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
  Application.Title := 'CrossSocket 1154 - Reconnect';
  LLogger := TExcLogger.Create;
  Application.OnException := @LLogger.Handle;
  Application.CreateForm(TFormReconnect, FormReconnect);
  Application.Run;
  LLogger.Free;
end.
