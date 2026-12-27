program _1455_DirClient;

{ Ops directory panel, client side: joins the published directory and lists every dependency it advertises.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Interfaces, Forms, _1455_DirClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1455_DirClient';
  { Stream failures happen before any log file exists, so the reason goes to a
    side file next to the exe instead of a modal dialog nobody can read. }
  try
    Application.CreateForm(TFormDirClient, FormDirClient);
  except
    on E: Exception do
      begin
        with TStringList.Create do
          try
            Add(E.ClassName + ': ' + E.Message);
            SaveToFile('_1455_DirClient_boot_error.txt');
          finally
            Free;
          end;
      end;
  end;
  Application.Run;
end.