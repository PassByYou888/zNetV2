program _1401_HelloClient;

{ 1401 - ZNet command bench, client executable.

  Start 1400 first and press its listen button, then run this one and press
  connect. No command line arguments are required. }

uses
  Vcl.Forms,
  _1401_HelloClientForm in '_1401_HelloClientForm.pas' {FormHelloClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'ZNet 命令实验台 · 客户端';
  Application.CreateForm(TFormHelloClient, FormHelloClient);
  Application.Run;
end.
