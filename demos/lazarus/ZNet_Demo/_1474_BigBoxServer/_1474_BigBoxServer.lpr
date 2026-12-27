program _1474_BigBoxServer;

{ Big box, service side: large file storage in 1 MB slices.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1474_BigBoxServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1474_BigBoxServer';
  Application.CreateForm(TFormBigBoxServer, FormBigBoxServer);
  Application.Run;
end.