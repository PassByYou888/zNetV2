program _1402_FileServer;

{ 1402 - double tunnel file service, server executable.

  Runs standalone: start the service, then connect with 1403. The receive tunnel
  takes commands, the send tunnel takes file bytes; ports default to 9930/9931.

  Lazarus / LCL build of the Delphi original: same form, same ZNet double tunnel
  service, Synapse transport (see _PORT_STATUS.md for why not CrossSocket). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1402_FileServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 双隧道文件服务 · 服务端';
  Application.CreateForm(TFormFileServer, FormFileServer);
  Application.Run;
end.