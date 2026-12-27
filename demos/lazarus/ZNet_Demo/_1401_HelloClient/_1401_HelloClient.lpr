program _1401_HelloClient;

{ 1401 - ZNet command bench, client executable.

  Runs standalone: start the 1400 server first, press "连接", then fire any of
  the six commands and read the answer in the row it belongs to. No command line
  arguments are required.

  Lazarus / LCL build of the Delphi original: same form, same ZNet transport,
  same CrossSocket engine, only the widgetset changed. }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1401_HelloClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 命令实验台 · 客户端';
  Application.CreateForm(TFormHelloClient, FormHelloClient);
  Application.Run;
end.
