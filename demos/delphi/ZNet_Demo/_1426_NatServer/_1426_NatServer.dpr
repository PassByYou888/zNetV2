program _1426_NatServer;

{ 1426 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1426_NatServerForm in '_1426_NatServerForm.pas' {FormNatServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1426';
  Application.CreateForm(TFormNatServer, FormNatServer);
  Application.Run;
end.