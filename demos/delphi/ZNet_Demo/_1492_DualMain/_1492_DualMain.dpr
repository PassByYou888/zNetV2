program _1492_DualMain;

{ 1492 - dual main thread, VCL edition.

  Refresh of Z:\ZNetDemo\Examples\146_C4_work_in_thread (console, C4, no UI).
  Same idea, now with a window: the whole ZNet pair runs inside a simulated
  main thread while the RTL thread keeps painting the form.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The form documents the click order and the port it listens on. }

uses
  Vcl.Forms,
  _1492_DualMainForm in '_1492_DualMainForm.pas' {FormDualMain};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1492';
  Application.CreateForm(TFormDualMain, FormDualMain);
  Application.Run;
end.
