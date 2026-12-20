program _1400_ZNetSuite;

{ 1400 - ZNet interactive suite.

  One ordinary VCL window that walks the ZNet stack end to end. Both ends of
  every experiment - listener and client - live inside this process, so the demo
  needs no second exe and no command line: start it, press "启动监听", then
  "连接本机".

  The whole UI is described in _1400_ZNetSuiteForm.dfm. Nothing is created in
  code except the two ZNet endpoints and the pump timer, so the window can be
  resized and maximised like any other application.

  Evidence the run left behind sits next to the exe:
      _1400_ZNetSuite_run.log     start/stop stamps and the screenshot name
      _1400_ZNetSuite_screen.png  last frame before the window closed }

uses
  Vcl.Forms,
  { The shared kit brings two things every demo in this collection has: the
    layout self audit (UI_AUDIT_LOG) and the evidence hook that writes the run
    log and the exit screenshot next to the exe. }
  _1400_Kit,
  _1400_ZNetSuiteForm in '_1400_ZNetSuiteForm.pas' {FormSuite};

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'ZNet 套件（1400）';
  Application.CreateForm(TFormSuite, FormSuite);
  Application.Run;
end.
