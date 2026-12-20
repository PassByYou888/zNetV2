# layoutfix.ps1 - dot-source helpers for patching a converted .lfm.
#
# These are the same three edits every ported page needs after dfm2lfm:
#   1. FixGrid     - LCL has no TGridPanel, so the statistics grid becomes a plain
#                    TPanel and its labels are placed by explicit column maths.
#   2. SetFirstProp- set a property on one object, without touching its children.
#   3. AdjustCard1 - raise the card-1 buttons and move the hint line below them,
#                    because the 13 pt hint label eats the 4 px gap the .dfm had.
#
# Dot-source it: `. Q:\ZNet_Demo\Common\tools\layoutfix.ps1`

function FixGrid {
  param([string]$Path, [int]$Cols, [int]$Width, [int]$CapTop = 2, [int]$ValTop = 30)

  $l = [System.Collections.Generic.List[string]]::new([System.IO.File]::ReadAllLines($Path))
  $start = -1
  for ($i = 0; $i -lt $l.Count; $i++) { if ($l[$i] -match 'ColumnCollection = <') { $start = $i; break } }
  if ($start -ge 0) {
    $r = -1; for ($i = $start; $i -lt $l.Count; $i++) { if ($l[$i] -match 'RowCollection = <') { $r = $i; break } }
    $stop = -1; for ($i = $r; $i -lt $l.Count; $i++) { if ($l[$i] -match 'end>') { $stop = $i; break } }
    if ($r -lt 0 -or $stop -lt 0) { throw "grid collection blocks not paired in $Path" }
    $l.RemoveRange($start, $stop - $start + 1)
  }
  for ($i = 0; $i -lt $l.Count; $i++) {
    if ($l[$i] -match 'object FStatGrid: TGridPanel') { $l[$i] = $l[$i].Replace('TGridPanel', 'TPanel') }
  }
  $cur = ''
  $slot = [int]($Width / $Cols) - 8
  for ($i = 0; $i -lt $l.Count; $i++) {
    if ($l[$i] -match '^\s*object (FStat(Cap|Val)(\d)): TLabel') {
      $num = [int]$Matches[3]; $isVal = ($Matches[2] -eq 'Val'); $cur = 'x'
      $left = [int]((($num - 1) * $Width) / $Cols) + 4
      $top = if ($isVal) { $ValTop } else { $CapTop }
      $setL = $false; $setT = $false; continue
    }
    if ($cur -ne '') {
      if (-not $setL -and $l[$i] -match '^(\s*)Left = ') { $l[$i] = $Matches[1] + "Left = $left"; $setL = $true; continue }
      if (-not $setT -and $l[$i] -match '^(\s*)Top = ') { $l[$i] = $Matches[1] + "Top = $top"; $setT = $true; continue }
      if ($l[$i] -match '^(\s*)Width = ') { $l[$i] = $Matches[1] + "Width = $slot"; continue }
      # The .dfm left the grid's own Align/BorderSpacing on every cell. With a
      # plain TPanel behind them those would either stretch each label over the
      # whole panel (alClient) or shift it by the old grid margins, so both go.
      if ($l[$i] -match '^\s*Align = al') { $l.RemoveAt($i); $i--; continue }
      if ($l[$i] -match '^\s*BorderSpacing\.') { $l.RemoveAt($i); $i--; continue }
      if ($l[$i] -match '^\s*end\s*$') { $cur = '' }
    }
  }
  [System.IO.File]::WriteAllText($Path, ([System.String]::Join("`r`n", $l)) + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function FixStatGridAuto {
  param([string]$Path)
  $cols = (Select-String -Path $Path -Pattern 'object FStatCap\d+: TLabel').Count
  if ($cols -le 0) { return "no stat grid in $Path" }
  $w = 0
  $m = Select-String -Path $Path -Pattern 'object FStatGrid:' -Context 0,6
  foreach ($c in $m.Context.PostContext) { if ($c -match '^\s+Width = (\d+)') { $w = [int]$Matches[1] } }
  if ($w -le 0) { throw "no width for the stat grid in $Path" }
  FixGrid -Path $Path -Cols $cols -Width $w
  "stat grid: $cols columns over $w px"
}

function SetFirstProp {
  param([string]$Path, [string]$Obj, [hashtable]$Props)

  $l = [System.Collections.Generic.List[string]]::new([System.IO.File]::ReadAllLines($Path))
  $inObj = $false; $indLen = 0; $hits = 0
  for ($i = 0; $i -lt $l.Count; $i++) {
    $m = [regex]::Match($l[$i], '^(\s*)object ' + [regex]::Escape($Obj) + ': ')
    if ($m.Success) { $inObj = $true; $indLen = $m.Groups[1].Value.Length; continue }
    if ($inObj) {
      $om = [regex]::Match($l[$i], '^(\s*)object ')
      if ($om.Success) { if ($om.Groups[1].Value.Length -gt $indLen) { $inObj = $false }; continue }
      if ($l[$i] -match ('^\s{' + $indLen + '}\s{0,1}end\s*$')) { $inObj = $false; continue }
      foreach ($k in $Props.Keys) {
        if ($l[$i] -match ('^(\s*)' + [regex]::Escape($k) + ' = ')) { $l[$i] = $Matches[1] + "$k = $($Props[$k])"; $hits++ }
      }
    }
  }
  [System.IO.File]::WriteAllText($Path, ([System.String]::Join("`r`n", $l)) + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
  if ($hits -eq 0) { throw "SetFirstProp: $Obj has none of $($Props.Keys -join ',') in $Path" }
}

function AdjustCard1 {
  param([string]$Path)

  $l = [System.Collections.Generic.List[string]]::new([System.IO.File]::ReadAllLines($Path))
  $inBody = $false; $ind = $null; $changed = 0; $isBtn = $false
  for ($i = 0; $i -lt $l.Count; $i++) {
    $m = [regex]::Match($l[$i], '^(\s*)object FCard1Body: ')
    if ($m.Success) { $inBody = $true; $ind = $m.Groups[1].Value; continue }
    if ($inBody) {
      if ($l[$i] -match ('^' + [regex]::Escape($ind) + 'end\s*$')) { $inBody = $false; continue }
      if ($l[$i] -match ('^' + [regex]::Escape($ind) + '\s*object (\w+): TButton')) { $isBtn = $true }
      elseif ($l[$i] -match ('^' + [regex]::Escape($ind) + '\s*object ')) { $isBtn = $false }
      if ($isBtn -and $l[$i] -match '^(\s*)Top = 18$') { $l[$i] = $Matches[1] + 'Top = 10'; $changed++ }
    }
  }
  [System.IO.File]::WriteAllText($Path, ([System.String]::Join("`r`n", $l)) + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
  "card1 buttons raised: $changed"
}
