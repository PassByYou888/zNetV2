program _1455_DirClient;

{ 1455 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1455_DirClientForm in '_1455_DirClientForm.pas' {FormDirClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1455';
  Application.CreateForm(TFormDirClient, FormDirClient);
  Application.Run;
end.