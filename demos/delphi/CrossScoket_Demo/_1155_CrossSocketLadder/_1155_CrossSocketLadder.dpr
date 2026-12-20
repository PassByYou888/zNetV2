program _1155_CrossSocketLadder;

{ Demo 1155 - server + client in one process, target raised step by step.
  Files it reads or writes live next to the .exe and carry its name. }

uses
  Vcl.Forms,
  _1155_CrossSocketLadderForm in '_1155_CrossSocketLadderForm.pas' {FormLadder},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas',
  _115x_EngineKit in '..\Common\_115x_EngineKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1155 - Ladder';
  Application.CreateForm(TFormLadder, FormLadder);
  Application.Run;
end.
