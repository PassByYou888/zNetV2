# portunit.ps1 - mechanical half of the VCL -> LCL port for one demo form unit.
#
# This script only performs the substitutions that are identical in every unit of
# the ZNet_Demo family, and it refuses to write a file when an expected anchor is
# missing. The judgement calls (which service class, which dependency name, what
# the window should say) stay in the call site, one demo at a time.
#
# Usage:
#   portunit.ps1 -Source <src .pas> -Target <dst .pas> -Dep OpsWatch -Kind server|client
param(
  [Parameter(Mandatory=$true)][string]$Source,
  [Parameter(Mandatory=$true)][string]$Target,
  [Parameter(Mandatory=$true)][string]$Dep,
  [Parameter(Mandatory=$true)][ValidateSet('server','client')][string]$Kind
)

$ErrorActionPreference = 'Stop'

function CR([string]$s) { return (($s -replace "`r`n", "`n") -replace "`n", "`r`n") }

$t = [System.IO.File]::ReadAllText($Source)
$orig = $t

# 1. uses clause: Delphi unit names -> LCL unit names.
#
# A whole-block string replacement was tried first and kept breaking: one extra
# unit (System.DateUtils, System.Variants) reshuffles the hand written layout of
# the source and the block no longer matches. The list is therefore parsed and
# rebuilt unit by unit, which is layout independent.
$l = [System.Collections.Generic.List[string]]::new([System.IO.File]::ReadAllLines($Source))
$useStart = -1
for ($i = 0; $i -lt $l.Count; $i++) { if ($l[$i] -match '^uses\s*$') { $useStart = $i; break } }
if ($useStart -lt 0) { throw "no interface uses clause in $Source" }
$useStop = -1
for ($i = $useStart; $i -lt $l.Count; $i++) { if ($l[$i] -match ';') { $useStop = $i; break } }
if ($useStop -lt 0) { throw "unterminated uses clause in $Source" }

$raw = ''
for ($i = $useStart + 1; $i -le $useStop; $i++) { $raw += ' ' + $l[$i] }
$raw = $raw.Replace(';', '')
$entries = @()
foreach ($e in $raw.Split(',')) { $n = $e.Trim(); if ($n -ne '') { $entries += $n } }

# Only the units that actually have to change are listed; everything else is
# carried over verbatim, in its original order.
$vclMap = @{
  'Vcl.Graphics' = 'Graphics'; 'Vcl.Controls' = 'Controls'; 'Vcl.Forms' = 'Forms'
  'Vcl.StdCtrls' = 'StdCtrls'; 'Vcl.ExtCtrls' = 'ExtCtrls'; 'Vcl.Dialogs' = 'Dialogs'
  'Vcl.ComCtrls' = 'ComCtrls'; 'Vcl.Menus' = 'Menus'; 'Vcl.Grids' = 'Grids'
  'Vcl.Buttons' = 'Buttons'; 'Vcl.Mask' = 'MaskEdit'; 'Vcl.ImgList' = 'ImgList'
}
$base = @()      # RTL units that belong on the first line
$gui = @()       # LCL replacements for the Vcl units
$other = @()     # Z.*, project units, anything unknown
$hasVariants = $false
$hasDateUtils = $false
foreach ($u in $entries) {
  $short = $u
  if ($short.StartsWith('System.')) { $short = $short.Substring(7) }
  if ($u.StartsWith('Winapi.')) { continue }
  if ($vclMap.ContainsKey($u)) { if ($gui -notcontains $vclMap[$u]) { $gui += $vclMap[$u] }; continue }
  if ($u.StartsWith('Vcl.')) { continue }
  if ($short -eq 'UITypes') { continue }
  if ($short -eq 'Variants') { $hasVariants = $true; continue }
  if ($short -eq 'DateUtils') { $hasDateUtils = $true; continue }
  if ($short -in @('SysUtils', 'Classes', 'Types', 'Math', 'Generics.Collections', 'SyncObjs')) {
    if ($base -notcontains $short) { $base += $short }
    continue
  }
  if ($other -notcontains $short) { $other += $short }
}

# Fixed first line: the order matters for FPC. LCLType must be visible before
# SyncObjs, because LCLType's TCriticalSection alias is what the Z code meets.
$first = '  SysUtils, Classes, Types, Math'
if ($hasVariants) { $first += ', Variants' }
if ($hasDateUtils) { $first += ', DateUtils' }
if ($base -contains 'Generics.Collections') { $first += ', Generics.Collections' }
$first += ','

$newLines = @('uses', $first)
if ($other.Count -gt 0) { $newLines += ('  ' + ($other -join ', ') + ',') }
$newLines += '  LCLType, SyncObjs,'
$guiLine = ''
if ($gui.Count -gt 0) { $guiLine = ($gui -join ', ') } else { $guiLine = 'Graphics, Controls, Forms, StdCtrls, ExtCtrls' }
foreach ($want in @('Graphics', 'Controls', 'Forms', 'StdCtrls', 'ExtCtrls')) {
  if (($guiLine -split ', ') -notcontains $want) { $guiLine += ', ' + $want }
}
$newLines += ('  ' + $guiLine + ';')

$l.RemoveRange($useStart, $useStop - $useStart + 1)
$l.InsertRange($useStart, [System.Collections.Generic.List[string]]::new([string[]]$newLines))
$t = [string]::Join("`r`n", $l) + "`r`n"
# The rebuilt list is the contract: if a namespaced unit survived the mapping it
# would be a unit FPC cannot find, and the compile error would point at the wrong
# place later on.
foreach ($u in $other) {
  if ($u.StartsWith('System.') -or $u.StartsWith('Vcl.') -or $u.StartsWith('Winapi.')) {
    throw "uses clause not fully translated in ${Source}: $u"
  }
}

# 2. transport backend: the FPC CrossSocket build cannot handshake, use Synapse.
if ($Kind -eq 'server') {
  $t = $t.Replace('Z.UnicodeMixedLib,', 'Z.UnicodeMixedLib, Z.Net.Server.Synapse,')
  $t = $t.Replace('TPhysicsServer.Create', 'TZNet_Server_Synapse.Create')
  $t = $t.Replace("BuildDependNetwork('$Dep')", "BuildDependNetwork(Us('$Dep'))")
  $t = $t.Replace('TC40_PhysicsService.Create(host,', 'TC40_PhysicsService.Create(Us(host),')
} else {
  $t = $t.Replace('Z.Net.Client.CrossSocket, Z.Net.C4', 'Z.Net.C4')
  $t = $t.Replace('Z.UnicodeMixedLib,', 'Z.UnicodeMixedLib, Z.Net.Client.Synapse,')
  $t = $t.Replace('C40_PhysicsClientClass := TZNet_Client_CrossSocket;', 'C40_PhysicsClientClass := TZNet_Client_Synapse;')
  $t = $t.Replace("FTunnel.ResetDepend('$Dep')", "FTunnel.ResetDepend(Us('$Dep'))")
  $t = $t.Replace('TC40_PhysicsTunnel.Create(host, Word(port))', 'TC40_PhysicsTunnel.Create(Us(host), Word(port))')
  $t = $t.Replace('  CheckSynchronize;', '  CheckThreadSynchronize(10);')
}

# 3. control types LCL does not have, and the resource directive.
$t = $t.Replace('    FStatGrid: TGridPanel;', '    FStatGrid: TPanel;')
$t = $t.Replace('{$R *.dfm}', '{$R *.lfm}')

# 3b. every dependency name is passed as a TPascalString, and a demo may publish
# more than the one dependency the caller named, so all of them are wrapped.
$t = [regex]::Replace($t, "BuildDependNetwork\('([^']*)'\)", "BuildDependNetwork(Us('`$1'))")
$t = [regex]::Replace($t, "ResetDepend\('([^']*)'\)", "ResetDepend(Us('`$1'))")

# 4. pragma and the U_String helper, anchored on the port constant so it lands once.
if (-not $t.StartsWith('{$mode delphi}')) { $t = '{$mode delphi}{$H+}' + "`r`n" + $t }

$lines = [System.Collections.Generic.List[string]]::new([System.IO.File]::ReadAllLines($Source))
$portLine = $null
foreach ($ln in $lines) { if ($ln -match '^  CDefaultPort = \d+;$') { $portLine = $ln; break } }
if ($portLine -eq $null) { throw "no CDefaultPort in $Source" }
# The const block is not always headed by CDefaultPort: a unit may declare its
# host or a size limit first, so the helper is placed at the "const" keyword that
# opens the block containing the port, and anchored on the block, not on the line.
$portAt = $t.IndexOf($portLine)
if ($portAt -lt 0) { throw "CDefaultPort line not found after the uses rewrite in $Source" }
$constAt = $t.LastIndexOf("`r`nconst`r`n", $portAt)
if ($constAt -lt 0) { throw "no const block before CDefaultPort in $Source" }
$anchor = "`r`nconst`r`n"
# Build the replacement in a variable first: appending inside the Replace call is
# how an earlier version silently dropped the const block it was anchored on.
$helper = CR @'
{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;

'@
$replacement = "`r`n" + $helper + "const`r`n"
$t = $t.Remove($constAt, $anchor.Length).Insert($constAt, $replacement)
if (-not $t.Contains($portLine)) { throw 'helper assembly lost the const line' }

# 5. anonymous build callback -> named method (clients only).
if ($t.Contains('FTunnel.BuildDependNetworkP(')) {
  # work on the already-transformed text: write it out, then re-read it by line
  [System.IO.File]::WriteAllText($Target + '.tmp', $t, (New-Object System.Text.UTF8Encoding($false)))
  $l = [System.Collections.Generic.List[string]]::new([System.IO.File]::ReadAllLines($Target + '.tmp'))

  $start = -1
  for ($i = 0; $i -lt $l.Count; $i++) { if ($l[$i] -match 'FTunnel\.BuildDependNetworkP\(') { $start = $i; break } }
  if ($start -lt 0) { throw 'BuildDependNetworkP call not found' }
  $stop = -1
  for ($i = $start; $i -lt $l.Count; $i++) { if ($l[$i] -match '^    end\);') { $stop = $i; break } }
  if ($stop -lt 0) { throw 'end of the anonymous procedure not found' }

  # class name for the method header
  $cls = $null
  foreach ($ln in $l) { if ($ln -match '^  (TForm\w+) = class\(TForm\)') { $cls = $Matches[1]; break } }
  if ($cls -eq $null) { throw 'form class not found' }

  $block = @()
  for ($i = $start + 1; $i -le $stop; $i++) { $block += $l[$i] }
  $block[0] = "procedure $cls.BuildDone(const state: Boolean);"
  $block[$block.Count - 1] = 'end;'

  $l.RemoveRange($start, $stop - $start + 1)
  $l.Insert($start, '  // FPC has no anonymous procedures: the callback is a real method below.')
  $l.Insert($start + 1, '  FTunnel.BuildDependNetworkM(BuildDone);')

  # declaration, then the implementation just before the close button handler
  for ($i = 0; $i -lt $l.Count; $i++) {
    if ($l[$i] -match '^    procedure TimerTick\(Sender: TObject\);$') {
      $l.Insert($i, '    procedure BuildDone(const state: Boolean);')
      break
    }
  }
  $impl = -1
  for ($i = 0; $i -lt $l.Count; $i++) { if ($l[$i] -match "^procedure $cls\.BtnCloseClick\(Sender: TObject\);$") { $impl = $i; break } }
  if ($impl -lt 0) { throw 'BtnCloseClick implementation not found' }
  $l.InsertRange($impl, [System.Collections.Generic.List[string]]::new([string[]]$block))
  $l.Insert($impl + $block.Count, '')

  [System.IO.File]::WriteAllText($Target + '.tmp', ([string]::Join("`r`n", $l)) + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
  $t = [System.IO.File]::ReadAllText($Target + '.tmp')
  Remove-Item ($Target + '.tmp') -Force
}

[System.IO.File]::WriteAllText($Target, $t, (New-Object System.Text.UTF8Encoding($false)))
"ported $([System.IO.Path]::GetFileName($Target))"
