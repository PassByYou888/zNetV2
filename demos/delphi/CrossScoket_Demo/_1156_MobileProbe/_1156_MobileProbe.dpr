program _1156_MobileProbe;

{ Demo 1156b - mobile target probe.

  The smallest windowed program that pulls in the CrossSocket engine, creates
  one engine and connects to a target: if this builds for a platform, that
  platform can take this library set, and the probe says plainly whether
  anything answered.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1156_MobileProbeForm in '_1156_MobileProbeForm.pas' {FormMobileProbe},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1156b - Mobile target probe';
  Application.CreateForm(TFormMobileProbe, FormMobileProbe);
  Application.Run;
end.
