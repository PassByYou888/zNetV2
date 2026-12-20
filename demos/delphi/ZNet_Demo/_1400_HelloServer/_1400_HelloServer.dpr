program _1400_HelloServer;

{ 1400 - ZNet command bench, server executable.

  Runs standalone: start it, press the listen button, then connect with the
  1401 client. No command line arguments are required. }

uses
  Vcl.Forms,
  _1400_HelloServerForm in '_1400_HelloServerForm.pas' {FormHelloServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'ZNet 命令实验台 · 服务端';
  Application.CreateForm(TFormHelloServer, FormHelloServer);
  Application.Run;
end.
