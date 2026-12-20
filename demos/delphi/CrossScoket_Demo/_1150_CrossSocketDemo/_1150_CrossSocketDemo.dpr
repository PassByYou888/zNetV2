program _1150_CrossSocketDemo;

{ Demo 1150 - scale lab: an echo listener and a load generator in one process,
  with the connection count, throughput and latency on one screen.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1150_CrossSocketDemoMain in '_1150_CrossSocketDemoMain.pas' {FormDemo},
  _1150_CrossSocketDemoEngine in '_1150_CrossSocketDemoEngine.pas',
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1150 - Scale lab';
  Application.CreateForm(TFormDemo, FormDemo);
  Application.Run;
end.
