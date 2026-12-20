program _1491_SyncClient;

{ 1491 - client side of the incremental sync pair. Partner: 1490 (port 10450).

  Standalone executable; run it from V:\Binary next to _1490_SyncServer.exe.
  See _1491_SyncClientForm.pas for the protocol, the click order and the
  unattended switches (/auto=1 /mode=sync|verify /shot=<png>) that let an
  acceptance run drive itself with no human at the mouse. }

uses
  Vcl.Forms,
  _1491_SyncClientForm in '_1491_SyncClientForm.pas' {FormSyncClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1491 incremental sync client';
  Application.CreateForm(TFormSyncClient, FormSyncClient);
  Application.Run;
end.