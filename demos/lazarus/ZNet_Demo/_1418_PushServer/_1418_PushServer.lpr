program _1418_PushServer;

{ Server push bench, server side: every gap it broadcasts demo/notice to all clients and counts the demo/ack replies that come back on their own route.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1418_PushServerForm;
{$R *.res}


begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1418_PushServer';
  Application.CreateForm(TFormPushServer, FormPushServer);
  Application.Run;
end.
