program _1407_RadioClient;

{ 1407 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1407_RadioClientForm in '_1407_RadioClientForm.pas' {FormRadioClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1407';
  Application.CreateForm(TFormRadioClient, FormRadioClient);
  Application.Run;
end.