program _1156_CrossSocketTeardown;

{ Demo 1156 - ramp, hold, one CloseAll, measure how long the server needs
  to drain. Files it reads or writes live next to the .exe. }

uses
  Vcl.Forms,
  _1156_CrossSocketTeardownForm in '_1156_CrossSocketTeardownForm.pas' {FormTeardown},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1156 - Teardown';
  Application.CreateForm(TFormTeardown, FormTeardown);
  Application.Run;
end.
