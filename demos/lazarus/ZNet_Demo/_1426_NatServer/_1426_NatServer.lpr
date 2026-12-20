program _1426_NatServer;

{ XNAT rendezvous: owns the reachable address, tunnels the visitor port back to whoever mapped the name.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1426_NatServerForm;

begin
  Application.Initialize;
  Application.Title := '_1426_NatServer';
  Application.CreateForm(TFormNatServer, FormNatServer);
  Application.Run;
end.