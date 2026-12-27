program _1475_BigBoxClient;

{ Big box, client side: uploads a large file in slices and verifies it comes back whole.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1475_BigBoxClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1475_BigBoxClient';
  Application.CreateForm(TFormBigBoxClient, FormBigBoxClient);
  Application.Run;
end.