program _1161_PortRefill;

{ Demo 1161 - port readback: Listen(host, 0), read LocalPort, dial it back.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1161_PortRefillForm in '_1161_PortRefillForm.pas' {FormPortRefill},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1161 - Port readback';
  Application.CreateForm(TFormPortRefill, FormPortRefill);
  Application.Run;
end.
