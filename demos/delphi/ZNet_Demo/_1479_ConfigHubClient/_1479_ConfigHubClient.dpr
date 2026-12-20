program _1479_ConfigHubClient;

{ 1477 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1479_ConfigHubClientForm in '_1479_ConfigHubClientForm.pas' {FormConfigHubClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1477';
  Application.CreateForm(TFormConfigHubClient, FormConfigHubClient);
  Application.Run;
end.