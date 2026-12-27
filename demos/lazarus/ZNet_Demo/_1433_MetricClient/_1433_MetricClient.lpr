program _1433_MetricClient;

{ Ops metric viewer, client side: declares one C4 dependency and polls gauges across the double tunnel.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Interfaces, Forms, _1433_MetricClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1433_MetricClient';
  { CreateFormBootGuard: a form that fails to stream leaves no trace on a headless
    machine, so the reason goes to a side file before the dialog appears. }
  try
    Application.CreateForm(TFormMetricClient, FormMetricClient);
  except
    on E: Exception do
      begin
        with TStringList.Create do
          try
            Add(E.ClassName + ': ' + E.Message);
            SaveToFile('_1433_MetricClient' + '_boot_error.txt');
          finally
            Free;
          end;
      end;
  end;
  Application.Run;
end.