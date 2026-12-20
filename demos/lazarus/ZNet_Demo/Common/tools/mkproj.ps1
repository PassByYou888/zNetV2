# mkproj.ps1 - create the .lpi and .lpr for one ported demo.
#
# Every ported demo gets the same project skeleton: the exe lands in ..\Binary,
# the compiler scratch goes to ..\Temp\dcu\<demo>, and the shared units in
# ..\Common are on the search path. The .lpi is derived from the template the
# first ported demo already carries, so the target layout cannot drift.
#
# The .lpr wraps CreateForm in a guard: a form whose .lfm cannot be streamed
# dies before the run log exists, and the default LCL handler only opens a modal
# dialog, which a scripted run never sees. The guard leaves the reason in
# <exe>_boot_error.txt next to the exe, which is where every other evidence file
# of this port already lives.
#
# Usage: mkproj.ps1 -Dir _1434_AlertServer -Unit _1434_AlertServerForm `
#                   -Class TFormAlertServer -Var FormAlertServer -Note "..."
param(
  [Parameter(Mandatory=$true)][string]$Dir,
  [Parameter(Mandatory=$true)][string]$Unit,
  [Parameter(Mandatory=$true)][string]$Class,
  [Parameter(Mandatory=$true)][string]$Var,
  [Parameter(Mandatory=$true)][string]$Note
)

$ErrorActionPreference = 'Stop'
$root = 'Q:\ZNet_Demo'
$target = Join-Path $root $Dir
if (-not (Test-Path $target)) { throw "missing demo directory: $target" }

$tpl = Get-Content (Join-Path $root '_1405_ChunkClient\_1405_ChunkClient.lpi') -Raw -Encoding UTF8
$lpi = $tpl.Replace('_1405_ChunkClientForm', $Unit).Replace('_1405_ChunkClient', $Dir).Replace('TFormChunkClient', $Class)
[System.IO.File]::WriteAllText((Join-Path $target "$Dir.lpi"), $lpi, (New-Object System.Text.UTF8Encoding($false)))

$lpr = @'
program @NAME@;

{ @NOTE@

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Interfaces, Forms, @UNIT@;

begin
  Application.Initialize;
  Application.Title := '@NAME@';
  { Stream failures happen before any log file exists, so the reason goes to a
    side file next to the exe instead of a modal dialog nobody can read. }
  try
    Application.CreateForm(@CLS@, @VAR@);
  except
    on E: Exception do
      begin
        with TStringList.Create do
          try
            Add(E.ClassName + ': ' + E.Message);
            SaveToFile('@NAME@_boot_error.txt');
          finally
            Free;
          end;
      end;
  end;
  Application.Run;
end.
'@
$lpr = $lpr.Replace('@NAME@', $Dir).Replace('@NOTE@', $Note).Replace('@UNIT@', $Unit).Replace('@CLS@', $Class).Replace('@VAR@', $Var)
[System.IO.File]::WriteAllText((Join-Path $target "$Dir.lpr"), $lpr, (New-Object System.Text.UTF8Encoding($false)))

"created $Dir.lpi and $Dir.lpr"
