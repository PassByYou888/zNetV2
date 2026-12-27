program _1495_C4Templet;

{ 1495 - Cloud 4.0 application templet

  Ported from Delphi VCL to Lazarus/FPC. The window lists the C4 registry and
  writes a RegisterC40(...) templet next to the exe. }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Interfaces, Forms, _1495_C4TempletForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1495_C4Templet';
  { Stream failures happen before any log file exists, so the reason goes to a
    side file next to the exe instead of a modal dialog nobody can read. }
  try
    Application.CreateForm(TFormC4Templet, C4TempletForm);
  except
    on E: Exception do
      begin
        with TStringList.Create do
          try
            Add(E.ClassName + ': ' + E.Message);
            SaveToFile('_1495_C4Templet_boot_error.txt');
          finally
            Free;
          end;
      end;
  end;
  Application.Run;
end.
