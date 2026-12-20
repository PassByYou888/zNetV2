# gridfix.ps1 - rewrite a converted .lfm's TGridPanel into a plain TPanel.
#
# Lazarus has no TGridPanel, and a .lfm that still names it fails to stream with
# EClassNotFound before the window exists. TPanel does not arrange its children,
# so the cell coordinates Delphi kept in ControlCollection have to become explicit
# Left/Top/Width/Height on each child, computed from the column and row ratios the
# .dfm already carried.
#
# Usage: gridfix.ps1 -Lfm Q:\ZNet_Demo\_1434_AlertServer\_1434_AlertServerForm.lfm
param(
  [Parameter(Mandatory=$true)][string]$Lfm
)

$ErrorActionPreference = 'Stop'
$lines = [System.Collections.Generic.List[string]]::new([System.IO.File]::ReadAllLines($Lfm))

function Prop-Int([int]$from, [int]$to, [string]$name) {
  for ($i = $from; $i -le $to; $i++) {
    if ($lines[$i] -match "^\s+$name = (\d+)\s*$") { return [int]$Matches[1] }
  }
  return $null
}

$fixed = 0
$g = 0
while ($g -lt $lines.Count) {
  if ($lines[$g] -notmatch '^(\s*)object (\w+): TGridPanel\s*$') { $g++; continue }
  $indent = $Matches[1]
  $gridName = $Matches[2]
  $bodyStart = $g + 1

  # the block ends at the matching "end" line at the object's own indent
  $bodyEnd = $lines.Count - 1
  for ($i = $bodyStart; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match "^$indent(end\s*$|object )") { $bodyEnd = $i - 1; break }
  }

  $gridW = Prop-Int $bodyStart $bodyEnd 'Width'
  $gridH = Prop-Int $bodyStart $bodyEnd 'Height'
  if (($null -eq $gridW) -or ($null -eq $gridH)) { throw "$gridName has no Width/Height in $Lfm" }

  # column and row ratios, plus the cell of every control, in file order
  $colVals = @(); $rowVals = @()
  $ctlName = @(); $ctlCol = @(); $ctlRow = @()
  $mode = ''
  $curName = ''; $curCol = $null; $curRow = $null
  for ($i = $bodyStart; $i -le $bodyEnd; $i++) {
    if ($lines[$i] -match '^\s+ColumnCollection = <') { $mode = 'col'; continue }
    if ($lines[$i] -match '^\s+RowCollection = <') { $mode = 'row'; continue }
    if ($lines[$i] -match '^\s+ControlCollection = <') { $mode = 'ctl'; continue }
    if ($mode -eq 'col' -and $lines[$i] -match '^\s+Value = ([\d\.]+)\s*$') { $colVals += [double]$Matches[1]; continue }
    if ($mode -eq 'row' -and $lines[$i] -match '^\s+Value = ([\d\.]+)\s*$') { $rowVals += [double]$Matches[1]; continue }
    if ($mode -eq 'ctl') {
      if ($lines[$i] -match '^\s+item\s*$') { $curName = ''; $curCol = $null; $curRow = $null; continue }
      if ($lines[$i] -match '^\s+Column = (\d+)\s*$') { $curCol = [int]$Matches[1]; continue }
      if ($lines[$i] -match '^\s+Row = (\d+)\s*$') { $curRow = [int]$Matches[1]; continue }
      if ($lines[$i] -match '^\s+Control = (\w+)\s*$') { $curName = $Matches[1]; continue }
      # the last item shares its closing "end" with the collection "end>", so that
      # line has to flush the pending record before the mode is cleared
      if ($lines[$i] -match '^\s+end>\s*$') {
        if ($curName -ne '') { $ctlName += $curName; $ctlCol += $curCol; $ctlRow += $curRow }
        $mode = ''; continue
      }
      # an ordinary item end: Column and Row are written around the Control line
      if ($lines[$i] -match '^\s+end\s*$') {
        if ($curName -ne '') { $ctlName += $curName; $ctlCol += $curCol; $ctlRow += $curRow }
        continue
      }
    }
  }
  if ($colVals.Count -eq 0) { $colVals = @(100) }
  if ($rowVals.Count -eq 0) { $rowVals = @(100) }

  # pixel edges from the ratios
  $colEdge = @(0)
  $sum = ($colVals | Measure-Object -Sum).Sum
  foreach ($v in $colVals) { $colEdge += [int][Math]::Round($colEdge[-1] + $gridW * $v / $sum) }
  $rowEdge = @(0)
  $sum = ($rowVals | Measure-Object -Sum).Sum
  foreach ($v in $rowVals) { $rowEdge += [int][Math]::Round($rowEdge[-1] + $gridH * $v / $sum) }

  # children get explicit geometry; 2 px inset keeps neighbouring cells apart
  for ($k = 0; $k -lt $ctlName.Count; $k++) {
    $c = $ctlCol[$k]; $r = $ctlRow[$k]
    if (($null -eq $c) -or ($null -eq $r)) { throw "control $($ctlName[$k]) has no cell in $Lfm" }
    if (($c + 1 -ge $colEdge.Count) -or ($r + 1 -ge $rowEdge.Count)) { throw "cell out of range for $($ctlName[$k]) in $Lfm" }
    $x = $colEdge[$c]; $y = $rowEdge[$r]
    $w = $colEdge[$c + 1] - $x; $h = $rowEdge[$r + 1] - $y
    $done = $false
    for ($i = $bodyStart; $i -le $bodyEnd -and (-not $done); $i++) {
      if ($lines[$i] -match "^\s+object $($ctlName[$k]): ") {
        for ($j = $i + 1; $j -le $bodyEnd; $j++) {
          if ($lines[$j] -match '^(\s+)Left = -?\d+$') { $lines[$j] = $Matches[1] + 'Left = ' + ($x + 2); continue }
          if ($lines[$j] -match '^(\s+)Top = -?\d+$') { $lines[$j] = $Matches[1] + 'Top = ' + ($y + 2); continue }
          if ($lines[$j] -match '^(\s+)Width = \d+$') { $lines[$j] = $Matches[1] + 'Width = ' + ($w - 4); continue }
          if ($lines[$j] -match '^(\s+)Height = \d+$') { $lines[$j] = $Matches[1] + 'Height = ' + ($h - 4); continue }
          # Delphi's grid children are alClient and the grid places them per cell.
          # A plain TPanel would stack every alClient child on the whole surface,
          # so the alignment goes away and the explicit rect above takes over.
          if ($lines[$j] -match '^(\s+)Align = alClient$') { $lines[$j] = $Matches[1] + 'Align = alNone'; continue }
          if ($lines[$j] -match '^\s+object ') { break }
        }
        $done = $true
      }
    }
  }

  # drop the collections: they are contiguous, from ColumnCollection to the last
  # collection "end>" before the first TabOrder/child
  $first = -1
  for ($i = $bodyStart; $i -le $bodyEnd; $i++) {
    if ($lines[$i] -match '^\s+ColumnCollection = <') { $first = $i; break }
  }
  if ($first -ge 0) {
    $last = $first
    for ($i = $first; $i -le $bodyEnd; $i++) {
      if ($lines[$i] -match '^\s+(TabOrder = \d+|object )') { break }
      $last = $i
    }
    $lines.RemoveRange($first, $last - $first + 1)
  }

  $lines[$g] = $indent + 'object ' + $gridName + ': TPanel'
  $fixed++
  $g++
}

[System.IO.File]::WriteAllText($Lfm, ([string]::Join("`r`n", $lines)) + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
"gridfix: $fixed panel(s) rewritten in $(Split-Path $Lfm -Leaf)"
