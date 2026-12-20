program _1151_CrossSocketEchoServer;

{ Demo 1151 - CrossSocket echo server, standalone process.

  Pairs with 1152 (load client): one process listens and echoes, the other
  opens thousands of connections and measures the round trip.

  Same layout as the rest of this demo family: .dpr + .dproj + .dfm + .pas,
  everything compiled into ..\Binary, intermediates into ..\Temp. }

uses
  Vcl.Forms,
  _1151_CrossSocketEchoServerForm in '_1151_CrossSocketEchoServerForm.pas' {FormEcho},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas';

{ Shared application manifest: comctl32 v6 themed controls, system dpi aware.
  Kept in ..\Common so every demo in this folder looks the same. }
{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TFormEcho, FormEcho);
  Application.Run;
end.
