program _1446_AliasServer;

{ Ops alias desk, service side: keeps the alias table of the C4 Alias service and reports the whole map.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Interfaces, Forms, _1446_AliasServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1446_AliasServer';
  { Stream failures happen before any log file exists, so the reason goes to a
    side file next to the exe instead of a modal dialog nobody can read. }
  try
    Application.CreateForm(TFormAliasServer, FormAliasServer);
  except
    on E: Exception do
      begin
        with TStringList.Create do
          try
            Add(E.ClassName + ': ' + E.Message);
            SaveToFile('_1446_AliasServer_boot_error.txt');
          finally
            Free;
          end;
      end;
  end;
  Application.Run;
end.