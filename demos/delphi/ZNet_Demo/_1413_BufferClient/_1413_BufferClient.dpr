program _1413_BufferClient;

{ 1413 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1413_BufferClientForm in '_1413_BufferClientForm.pas' {FormBufferClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1413';
  Application.CreateForm(TFormBufferClient, FormBufferClient);
  Application.Run;
end.