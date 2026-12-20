program _1416_StreamServer;

{ 1416 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1416_StreamServerForm in '_1416_StreamServerForm.pas' {FormStreamServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1416';
  Application.CreateForm(TFormStreamServer, FormStreamServer);
  Application.Run;
end.