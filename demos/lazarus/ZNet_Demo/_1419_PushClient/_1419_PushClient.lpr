program _1419_PushClient;

{ Server push bench, client side: waits for demo/notice broadcasts and answers demo/ack unless the checkbox is cleared.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1419_PushClientForm;
{$R *.res}


begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1419_PushClient';
  Application.CreateForm(TFormPushClient, FormPushClient);
  Application.Run;
end.
