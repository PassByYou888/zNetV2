program _1465_TransitClient;

{ 1465 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1465_TransitClientForm in '_1465_TransitClientForm.pas' {FormTransitClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1465';
  Application.CreateForm(TFormTransitClient, FormTransitClient);
  Application.Run;
end.