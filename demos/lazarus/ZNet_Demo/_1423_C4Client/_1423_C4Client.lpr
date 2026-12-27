program _1423_C4Client;

{ C4 client console: declares the DemoEcho dependency, then calls its three stream commands and shows the catalogue.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1423_C4ClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1423_C4Client';
  Application.CreateForm(TFormC4Client, FormC4Client);
  Application.Run;
end.