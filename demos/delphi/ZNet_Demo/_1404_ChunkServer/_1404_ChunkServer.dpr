program _1404_ChunkServer;

{ 1404 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1404_ChunkServerForm in '_1404_ChunkServerForm.pas' {FormChunkServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1404';
  Application.CreateForm(TFormChunkServer, FormChunkServer);
  Application.Run;
end.