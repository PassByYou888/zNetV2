program _1413_BufferClient;

{ 1413 - complete-buffer bench, client executable.

  Pair with 1412. Connect, then send a 64 KB, 512 KB or 2 MB block; each row reports the server verdict and the md5 match.

  Lazarus / LCL build of the Delphi original: same form, same ZNet client, same
  command names, Synapse transport (see _PORT_STATUS.md for why not the FPC
  CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1413_BufferClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 完整缓冲台 · 客户端';
  Application.CreateForm(TFormBufferClient, FormBufferClient);
  Application.Run;
end.