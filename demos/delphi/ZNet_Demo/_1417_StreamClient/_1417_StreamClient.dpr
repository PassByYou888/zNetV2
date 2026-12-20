program _1417_StreamClient;

{ 1417 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1417_StreamClientForm in '_1417_StreamClientForm.pas' {FormStreamClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1417';
  Application.CreateForm(TFormStreamClient, FormStreamClient);
  Application.Run;
end.