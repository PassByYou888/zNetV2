program _1428_C4NatServer;

{ C4 gateway public side: XNAT endpoint owns the reachable ports and forwards every call to the mapped side.

  Ported from Delphi VCL to Lazarus/FPC. The transport and XNAT engine classes are
  the Synapse variants: the FPC CrossSocket backend of this library build cannot
  complete a handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1428_C4NatServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1428_C4NatServer';
  Application.CreateForm(TFormC4NatServer, FormC4NatServer);
  Application.Run;
end.