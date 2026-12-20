program _1478_ConfigHubServer;

{ 1476 - server side of the pair. 第十七轮：日志汇聚台。

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is 1477; the form unit documents the port and the
  exact click order. }

uses
  Vcl.Forms,
  _1478_ConfigHubServerForm in '_1478_ConfigHubServerForm.pas' {FormConfigHubServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1476';
  Application.CreateForm(TFormConfigHubServer, FormConfigHubServer);
  Application.Run;
end.