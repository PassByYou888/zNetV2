program _1409_CodecClient;

{ 1409 - structured field codec bench, client executable.

  Pair with 1408. Connect, then press one of the three send buttons: each one
  builds a different TDFE shape and shows the round trip time next to it.

  Lazarus / LCL build of the Delphi original: same form, same ZNet client, same
  'demo/dfe' stream command, Synapse transport (see _PORT_STATUS.md for why not
  the FPC CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1409_CodecClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 结构化字段编解码台 · 客户端';
  Application.CreateForm(TFormCodecClient, FormCodecClient);
  Application.Run;
end.
