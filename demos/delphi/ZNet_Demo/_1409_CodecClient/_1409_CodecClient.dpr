program _1409_CodecClient;

{ 1409 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1409_CodecClientForm in '_1409_CodecClientForm.pas' {FormCodecClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1409';
  Application.CreateForm(TFormCodecClient, FormCodecClient);
  Application.Run;
end.