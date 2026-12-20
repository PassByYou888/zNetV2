program _1440_AuditServer;

{ 1440 - server side of the pair.

  Standalone executable: start it from the Binary folder, no command line
  arguments. The matching partner is the other half of the pair; the form unit
  documents the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1440_AuditServerForm in '_1440_AuditServerForm.pas' {FormAuditServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1440';
  Application.CreateForm(TFormAuditServer, FormAuditServer);
  Application.Run;
end.