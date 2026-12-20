program _1408_CodecServer;

{ 1408 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1408_CodecServerForm in '_1408_CodecServerForm.pas' {FormCodecServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1408';
  Application.CreateForm(TFormCodecServer, FormCodecServer);
  Application.Run;
end.