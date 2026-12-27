program _1432_MetricServer;

{ Ops metric collector, service side: publishes one C4 metric service and answers gauge queries over the double tunnel.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Interfaces, Forms, _1432_MetricServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1432_MetricServer';
  { CreateFormBootGuard: a form that fails to stream leaves no trace on a headless
    machine, so the reason goes to a side file before the dialog appears. }
  try
    Application.CreateForm(TFormMetricServer, FormMetricServer);
  except
    on E: Exception do
      begin
        with TStringList.Create do
          try
            Add(E.ClassName + ': ' + E.Message);
            SaveToFile('_1432_MetricServer' + '_boot_error.txt');
          finally
            Free;
          end;
      end;
  end;
  Application.Run;
end.