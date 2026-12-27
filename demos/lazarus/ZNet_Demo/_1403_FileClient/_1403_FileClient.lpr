program _1403_FileClient;

{ 1403 - double tunnel file service, client executable.

  Runs standalone: start 1402 first, then connect, then query and pull the
  payload the server shares. Ports default to 9931 (this side's receive tunnel)
  and 9930 (this side's send tunnel), which is the server's pair reversed.

  Lazarus / LCL build of the Delphi original: same form, same double tunnel
  client, Synapse transport (see _PORT_STATUS.md for why not CrossSocket). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1403_FileClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 双隧道文件服务 · 客户端';
  Application.CreateForm(TFormFileClient, FormFileClient);
  Application.Run;
end.