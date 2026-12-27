program _1445_ConfClient;

{ Ops config panel, client side: changes, reads and scripts the remote key/value store over one tunnel.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Interfaces, Forms, _1445_ConfClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1445_ConfClient';
  { Stream failures happen before any log file exists, so the reason goes to a
    side file next to the exe instead of a modal dialog nobody can read. }
  try
    Application.CreateForm(TFormConfClient, FormConfClient);
  except
    on E: Exception do
      begin
        with TStringList.Create do
          try
            Add(E.ClassName + ': ' + E.Message);
            SaveToFile('_1445_ConfClient_boot_error.txt');
          finally
            Free;
          end;
      end;
  end;
  Application.Run;
end.