program _1162_EngineLifecycle;

{ Demo 1162 - engine lifecycle: three release styles, live objects must hit zero.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1162_EngineLifecycleForm in '_1162_EngineLifecycleForm.pas' {FormEngineLifecycle},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1162 - Engine lifecycle';
  Application.CreateForm(TFormEngineLifecycle, FormEngineLifecycle);
  Application.Run;
end.
