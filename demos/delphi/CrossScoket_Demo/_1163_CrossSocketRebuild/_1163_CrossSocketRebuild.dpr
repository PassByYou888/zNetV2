program _1163_CrossSocketRebuild;

{ Demo 1163 - rebuild cost: drop the whole batch, dial it back, time the round.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1163_CrossSocketRebuildForm in '_1163_CrossSocketRebuildForm.pas' {FormRebuild},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1163 - Rebuild cost';
  Application.CreateForm(TFormRebuild, FormRebuild);
  Application.Run;
end.
