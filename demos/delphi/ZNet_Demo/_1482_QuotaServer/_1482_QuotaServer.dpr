program _1482_QuotaServer;

{ 1482 - server side of the metrics pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is 1483; the form unit documents the port and the
  exact click order. }

uses
  Vcl.Forms,
  _1482_QuotaServerForm in '_1482_QuotaServerForm.pas' {FormQuotaServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1482';
  Application.CreateForm(TFormQuotaServer, FormQuotaServer);
  Application.Run;
end.
