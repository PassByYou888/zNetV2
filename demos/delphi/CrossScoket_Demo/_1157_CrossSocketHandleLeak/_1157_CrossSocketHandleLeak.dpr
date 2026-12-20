program _1157_CrossSocketHandleLeak;

{ Demo 1157 - connect, hold, drop, repeat; check whether handles come back to
  the baseline. Files it reads or writes live next to the .exe. }

uses
  Vcl.Forms,
  _1157_CrossSocketHandleLeakForm in '_1157_CrossSocketHandleLeakForm.pas' {FormHandleLeak},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1157 - Handle leak';
  Application.CreateForm(TFormHandleLeak, FormHandleLeak);
  Application.Run;
end.
