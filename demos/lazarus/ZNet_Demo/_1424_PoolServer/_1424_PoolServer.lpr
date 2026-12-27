program _1424_PoolServer;

{ C4 service pool host: publishes one worker type three times (W1/W2/W3) so a single dependency fans out into three backends.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1424_PoolServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1424_PoolServer';
  Application.CreateForm(TFormPoolServer, FormPoolServer);
  Application.Run;
end.