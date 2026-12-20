program _1495_C4Templet;

{ 1495 - the C40 application template (the shell every C40 demo is cut from).

  Renamed from C40AppTemplet.* so the source directory follows the
  _1495_<Name> rule used by the rest of the collection. The unit, the form
  class and the form variable keep their original names on purpose: the DFM
  root object is still C40AppTempletForm, so renaming the published variable
  would buy nothing but risk.

  No startup data file: everything it needs it builds itself. }

uses
  Vcl.Forms,
  System.SysUtils,
  { Shared kit: layout self audit (UI_AUDIT_LOG) plus the evidence hook that
    leaves <exe>_run.log and <exe>_screen.png beside the exe on close. Every demo
    of the family links it; this template was the leftover that did not. }
  _1400_Kit,
  _1495_C4TempletForm in '_1495_C4TempletForm.pas' {C40AppTempletForm};

{$R *.res}


begin
  // System.ReportMemoryLeaksOnShutdown:=True;
  InitC40AppParamFromSystemCmdLine;
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TC40AppTempletForm, C40AppTempletForm);
  Application.Run;

end.
