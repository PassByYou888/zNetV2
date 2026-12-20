program _1405_ChunkClient;

{ 1405 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1405_ChunkClientForm in '_1405_ChunkClientForm.pas' {FormChunkClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1405';
  Application.CreateForm(TFormChunkClient, FormChunkClient);
  Application.Run;
end.