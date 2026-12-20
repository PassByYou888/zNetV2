program _1152_CrossSocketLoadClient;

{ Demo 1152 - CrossSocket load client, standalone process.

  Pairs with 1151: start the echo server first, then this client. The client
  owns the ramp, the payload and every counter; the server owns the accept and
  the answer.

  Same layout as the rest of this demo family: .dpr + .dproj + .dfm + .pas,
  everything compiled into ..\Binary, intermediates into ..\Temp. }

uses
  Vcl.Forms,
  _1152_CrossSocketLoadClientForm in '_1152_CrossSocketLoadClientForm.pas' {FormLoad},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas';

{ Shared application manifest: comctl32 v6 themed controls, system dpi aware. }
{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TFormLoad, FormLoad);
  Application.Run;
end.
