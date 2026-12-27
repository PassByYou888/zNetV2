program _1425_PoolClient;

{ C4 pool client: declares one worker dependency, then dispatches jobs across the three backends it was given.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1425_PoolClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1425_PoolClient';
  Application.CreateForm(TFormPoolClient, FormPoolClient);
  Application.Run;
end.