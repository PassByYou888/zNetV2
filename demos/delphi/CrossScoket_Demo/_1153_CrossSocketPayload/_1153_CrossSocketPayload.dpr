program _1153_CrossSocketPayload;

{ Demo 1153 - payload throughput bench, self driven in one process.

  One process, two independent engines: a local echo listener and a client that
  keeps a full payload in flight, so MB/s is measured without leaving the box.

  Same layout as the rest of this demo family: .dpr + .dproj + .dfm + .pas,
  everything compiled into ..\Binary, intermediates into ..\Temp. }

uses
  Vcl.Forms,
  _1153_CrossSocketPayloadForm in '_1153_CrossSocketPayloadForm.pas' {FormPayload},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{ Shared application manifest: comctl32 v6 themed controls, system dpi aware. }
{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TFormPayload, FormPayload);
  Application.Run;
end.
