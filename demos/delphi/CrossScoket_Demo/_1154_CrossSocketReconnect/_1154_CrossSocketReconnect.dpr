program _1154_CrossSocketReconnect;

{ Demo 1154 - server + client + forced drops in one process.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1154_CrossSocketReconnectForm in '_1154_CrossSocketReconnectForm.pas' {FormReconnect},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1154 - Reconnect';
  Application.CreateForm(TFormReconnect, FormReconnect);
  Application.Run;
end.
