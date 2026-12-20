program _1438_WatchServer;

{ 1438 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1438_WatchServerForm in '_1438_WatchServerForm.pas' {FormWatchServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1438';
  Application.CreateForm(TFormWatchServer, FormWatchServer);
  Application.Run;
end.