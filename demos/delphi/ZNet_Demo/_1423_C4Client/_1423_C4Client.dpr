program _1423_C4Client;

{ 1423 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1423_C4ClientForm in '_1423_C4ClientForm.pas' {FormC4Client};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1423';
  Application.CreateForm(TFormC4Client, FormC4Client);
  Application.Run;
end.