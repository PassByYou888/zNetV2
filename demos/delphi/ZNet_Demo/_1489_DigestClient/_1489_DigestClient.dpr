program _1489_DigestClient;

{ 1489 - client side of the digest pair.

  Standalone executable: start it from V:\Binary, next to _1488_DigestServer.exe.
  The partner is 1488; the form unit documents the port (10440), the click
  order and the unattended switches (/auto /shot=) that let an acceptance run
  drive itself without a human at the mouse. }

uses
  Vcl.Forms,
  _1489_DigestClientForm in '_1489_DigestClientForm.pas' {FormDigestClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1489';
  Application.CreateForm(TFormDigestClient, FormDigestClient);
  Application.Run;
end.
