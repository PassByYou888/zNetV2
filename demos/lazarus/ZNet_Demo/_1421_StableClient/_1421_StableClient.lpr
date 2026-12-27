program _1421_StableClient;

{ Stable session bench, client side: heartbeats over a stable session and can cut only the physical socket to watch the layer rebuild it.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1421_StableClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1421_StableClient';
  Application.CreateForm(TFormStableClient, FormStableClient);
  Application.Run;
end.