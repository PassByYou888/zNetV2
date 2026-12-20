program _1477_LogHubClient;

{ 1477 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1477_LogHubClientForm in '_1477_LogHubClientForm.pas' {FormLogHubClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1477';
  Application.CreateForm(TFormLogHubClient, FormLogHubClient);
  Application.Run;
end.