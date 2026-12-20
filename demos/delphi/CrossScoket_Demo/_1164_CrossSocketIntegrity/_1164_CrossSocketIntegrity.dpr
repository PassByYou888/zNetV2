program _1164_CrossSocketIntegrity;

{ Demo 1164 - integrity: fixed pattern out, echoed back, compared byte for byte.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1164_CrossSocketIntegrityForm in '_1164_CrossSocketIntegrityForm.pas' {FormIntegrity},
  _1164_IntegrityKit in '_1164_IntegrityKit.pas',
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1164 - Integrity';
  Application.CreateForm(TFormIntegrity, FormIntegrity);
  Application.Run;
end.
