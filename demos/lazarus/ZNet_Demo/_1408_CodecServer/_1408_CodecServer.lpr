program _1408_CodecServer;

{ 1408 - structured field codec bench, server executable.

  Pair with 1409. Start the listener, then let the client push order / sensor /
  note frames at the 'demo/dfe' stream command. Every field arrives with its own
  type tag, so the receipt can name the type it actually read instead of guessing
  from text.

  Lazarus / LCL build of the Delphi original: same form, same ZNet server, same
  stream command name, Synapse transport (see _PORT_STATUS.md for why not the
  FPC CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1408_CodecServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 结构化字段编解码台 · 服务端';
  Application.CreateForm(TFormCodecServer, FormCodecServer);
  Application.Run;
end.
