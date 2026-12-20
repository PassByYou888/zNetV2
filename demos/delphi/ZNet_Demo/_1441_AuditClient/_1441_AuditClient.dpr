program _1441_AuditClient;

{ 1441 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1441_AuditClientForm in '_1441_AuditClientForm.pas' {FormAuditClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1441';
  Application.CreateForm(TFormAuditClient, FormAuditClient);
  Application.Run;
end.