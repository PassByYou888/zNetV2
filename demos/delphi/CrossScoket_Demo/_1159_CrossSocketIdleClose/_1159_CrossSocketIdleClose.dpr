program _1159_CrossSocketIdleClose;

{ Demo 1159 - measure how long an idle CloseAll / Shutdown needs to reach zero.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1159_CrossSocketIdleCloseForm in '_1159_CrossSocketIdleCloseForm.pas' {FormIdleClose},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1159 - Idle close';
  Application.CreateForm(TFormIdleClose, FormIdleClose);
  Application.Run;
end.
