program _1497_FS3VaultServer;

{ 1497 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1497_FS3VaultServerForm in '_1497_FS3VaultServerForm.pas' {FormFS3VaultServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1497';
  Application.CreateForm(TFormFS3VaultServer, FormFS3VaultServer);
  Application.Run;
end.