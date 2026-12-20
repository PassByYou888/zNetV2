program _1490_SyncServer;

{ 1490 - source side of the incremental sync pair.

  Standalone executable: start it from V:\Binary, next to _1491_SyncClient.exe.
  The partner is 1491; the form unit carries the port (10450) and the click
  order. Unattended switches: /auto=1 /dir=<tree> /port=10450 /shot=<png>
  /after=<seconds> /quit=1 - enough for an acceptance run that photographs
  itself and leaves no window behind.

  The server keeps only the manifest; the bytes come from the source tree on
  every fetch, so what it hands out is always what is on disk. }

uses
  Vcl.Forms,
  _1490_SyncServerForm in '_1490_SyncServerForm.pas' {FormSyncServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1490';
  Application.CreateForm(TFormSyncServer, FormSyncServer);
  Application.Run;
end.
