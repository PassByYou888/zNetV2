program _1429_C4NatClient;

{ C4 gateway private side: loopback-only command service published through XNAT under a name.

  Ported from Delphi VCL to Lazarus/FPC. The transport and XNAT engine classes are
  the Synapse variants: the FPC CrossSocket backend of this library build cannot
  complete a handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1429_C4NatClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1429_C4NatClient';
  Application.CreateForm(TFormC4NatClient, FormC4NatClient);
  Application.Run;
end.