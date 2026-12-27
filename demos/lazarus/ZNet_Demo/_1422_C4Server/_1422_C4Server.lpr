program _1422_C4Server;

{ C4 service host: publishes the DemoEcho service and counts the ping / add / time calls made through the NoAuth double tunnel.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1422_C4ServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1422_C4Server';
  Application.CreateForm(TFormC4Server, FormC4Server);
  Application.Run;
end.