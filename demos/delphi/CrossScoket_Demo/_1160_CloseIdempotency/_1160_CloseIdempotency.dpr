program _1160_CloseIdempotency;

{ Demo 1160 - close idempotency: the same idle batch closed twice, timed.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1160_CloseIdempotencyForm in '_1160_CloseIdempotencyForm.pas' {FormCloseIdem},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1160 - Close idempotency';
  Application.CreateForm(TFormCloseIdem, FormCloseIdem);
  Application.Run;
end.
