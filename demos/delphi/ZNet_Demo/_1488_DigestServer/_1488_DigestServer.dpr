program _1488_DigestServer;

{ 1488 - server side of the parallel digest pair.

  Standalone executable, no command line arguments. The matching client is
  1489; the form unit carries the port (10440) and the click order.

  The server does no hashing of its own: it keeps the manifests the clients
  publish, hands them back for comparison, and stores them on disk so a
  restart does not lose the reference copy. }

uses
  Vcl.Forms,
  _1488_DigestServerForm in '_1488_DigestServerForm.pas' {FormDigestServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1488';
  Application.CreateForm(TFormDigestServer, FormDigestServer);
  Application.Run;
end.
