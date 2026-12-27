program _1427_NatClient;

{ XNAT mapped side: a loopback-only service published under a name through the rendezvous on 1426.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1427_NatClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1427_NatClient';
  Application.CreateForm(TFormNatClient, FormNatClient);
  Application.Run;
end.