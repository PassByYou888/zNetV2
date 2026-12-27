program _1420_StableServer;

{ Stable session bench, server side: hosts a stable session layer and answers demo/ping heartbeats on both the physical and the stable command table.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1420_StableServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1420_StableServer';
  Application.CreateForm(TFormStableServer, FormStableServer);
  Application.Run;
end.