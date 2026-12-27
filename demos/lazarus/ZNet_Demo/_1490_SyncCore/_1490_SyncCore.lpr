program _1490_SyncCore;

{ Incremental patch bench: plan, apply, re-verify on a pair of trees next to the exe.

  Ported from <source-root>\ZNet_Demo\_1490_SyncCore, which was two FPC console programs
  (_1490_PatchCoreTest, _1490_JobProbe) and no form at all. This build keeps the
  arithmetic - the same _1490_PatchCore and _1488_DigestCore units - and puts a
  window in front of it, so the plan and the transfer can be watched instead of
  read out of a console buffer. }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Interfaces, Forms, _1490_SyncCoreForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1490_SyncCore';
  { Stream failures happen before any log file exists, so the reason goes to a
    side file next to the exe instead of a modal dialog nobody can read. }
  try
    Application.CreateForm(TFormSyncCore, FormSyncCore);
  except
    on E: Exception do
      begin
        with TStringList.Create do
          try
            Add(E.ClassName + ': ' + E.Message);
            SaveToFile('_1490_SyncCore_boot_error.txt');
          finally
            Free;
          end;
      end;
  end;
  Application.Run;
end.