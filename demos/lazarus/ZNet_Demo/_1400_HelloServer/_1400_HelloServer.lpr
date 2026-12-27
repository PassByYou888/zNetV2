program _1400_HelloServer;

{ 1400 - ZNet command bench, server executable.

  Runs standalone: start it, press the listen button, then connect with the
  1401 client. No command line arguments are required.

  Lazarus / LCL build of the Delphi original. The window is the same form, the
  transport is the same Z.Net service over the same CrossSocket engine; only the
  widgetset changed, so the two builds show the same behaviour side by side. }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1400_HelloServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 命令实验台 · 服务端';
  Application.CreateForm(TFormHelloServer, FormHelloServer);
  Application.Run;
end.
