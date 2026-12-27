program _1412_BufferServer;

{ 1412 - complete-buffer bench, server executable.

  Pair with 1413. Start the listener; every block that arrives carries its own md5 in the first 32 bytes and the server recomputes it over the payload before it answers with a notification.

  Lazarus / LCL build of the Delphi original: same form, same ZNet server, same
  command names, Synapse transport (see _PORT_STATUS.md for why not the FPC
  CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1412_BufferServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 完整缓冲台 · 服务端';
  Application.CreateForm(TFormBufferServer, FormBufferServer);
  Application.Run;
end.