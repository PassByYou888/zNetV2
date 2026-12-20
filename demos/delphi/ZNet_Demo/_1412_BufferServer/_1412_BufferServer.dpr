program _1412_BufferServer;

{ 1412 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1412_BufferServerForm in '_1412_BufferServerForm.pas' {FormBufferServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1412';
  Application.CreateForm(TFormBufferServer, FormBufferServer);
  Application.Run;
end.