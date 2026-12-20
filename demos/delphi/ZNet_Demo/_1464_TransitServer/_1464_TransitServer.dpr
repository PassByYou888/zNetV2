program _1464_TransitServer;

{ 1464 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1464_TransitServerForm in '_1464_TransitServerForm.pas' {FormTransitServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1464';
  Application.CreateForm(TFormTransitServer, FormTransitServer);
  Application.Run;
end.