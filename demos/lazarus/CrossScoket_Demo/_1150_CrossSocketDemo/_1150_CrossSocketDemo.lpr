program _1150_CrossSocketDemo;

{ Demo 1150 - scale lab: an echo listener and a load generator in one process,
  with the connection count, throughput and latency on one screen.

  Lazarus / FPC port of the Delphi VCL demo. Files it reads or writes live next
  to the .exe and carry its name. }

{$mode objfpc}{$H+}

{ On Unix the RTL needs a thread manager linked before anything else,
  otherwise the Z.Core compute pool aborts at unit init (error 232). }
uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, SysUtils, Classes, LCLProc,
  _CS_Kit,
  _1150_CrossSocketDemoMain in '_1150_CrossSocketDemoMain.pas' {FormDemo},
  _1150_CrossSocketDemoEngine in '_1150_CrossSocketDemoEngine.pas';
{$R *.res}

type
  { FPC will not assign a plain procedure to TExceptionEvent, it has to be a
    method - the same rule that forces @Method everywhere else in this port.

    The handler matters beyond tidiness: an uncaught exception would open a
    modal box, and a modal box in an unattended run (the -auto switch exists
    precisely for that) means a window nobody closes. Logging the class, the
    message and a backtrace keeps the run diagnosable and lets the program end
    on its own. }
  TExcLogger = class
  public
    procedure Handle(Sender: TObject; E: Exception);
  end;

procedure TExcLogger.Handle(Sender: TObject; E: Exception);
var
  F: TextFile;
  LPath: string;
begin
  LPath := ExtractFilePath(ParamStr(0)) + '_1150_CrossSocketDemo_exception.log';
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
  Application.Title := 'CrossSocket 1150 - Scale lab';
  LLogger := TExcLogger.Create;
  Application.OnException := @LLogger.Handle;
  Application.CreateForm(TFormDemo, FormDemo);
  Application.Run;
  LLogger.Free;
end.
