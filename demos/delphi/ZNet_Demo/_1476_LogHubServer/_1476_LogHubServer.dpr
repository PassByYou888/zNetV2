program _1476_LogHubServer;

{ 1476 - server side of the pair. 第十七轮：日志汇聚台。

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is 1477; the form unit documents the port and the
  exact click order. }

uses
  Vcl.Forms,
  _1476_LogHubServerForm in '_1476_LogHubServerForm.pas' {FormLogHubServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1476';
  Application.CreateForm(TFormLogHubServer, FormLogHubServer);
  Application.Run;
end.