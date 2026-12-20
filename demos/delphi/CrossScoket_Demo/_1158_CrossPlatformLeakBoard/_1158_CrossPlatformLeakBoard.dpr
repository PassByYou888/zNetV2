program _1158_CrossPlatformLeakBoard;

{ Demo 1158 - reads the leaklab logs sitting next to the .exe and turns them
  into one chart plus a verdict. Inputs and exports carry this .exe's name. }

uses
  Vcl.Forms,
  _1158_CrossPlatformLeakBoardForm in '_1158_CrossPlatformLeakBoardForm.pas' {FormLeakBoard},
  _115x_BenchKit in '..\Common\_115x_BenchKit.pas';

{$R '..\Common\_CS_App.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'CrossSocket 1158 - Cross platform leak board';
  Application.CreateForm(TFormLeakBoard, FormLeakBoard);
  Application.Run;
end.
