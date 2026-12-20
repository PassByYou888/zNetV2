program _1439_WatchClient;

{ 1439 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1439_WatchClientForm in '_1439_WatchClientForm.pas' {FormWatchClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1439';
  Application.CreateForm(TFormWatchClient, FormWatchClient);
  Application.Run;
end.