# lfmtune.ps1 - fix the two layout defects that the shared card template carries.
#
# The original Delphi forms put FHint four pixels under the button row and set
# the value labels to a 35 px font inside a 33 px cell. Delphi let both slide;
# LCL reports them as OVER and CLIP, and this port treats those reports as
# defects. Two rules, both geometry only, no behaviour:
#
#   1. FHint inside a card body is pushed to Top = 56 so it clears the buttons.
#   2. FStatVal* labels drop from a 35 px font to 32 px so the value fits the
#      grid cell the .dfm ratios carve out.
#
# Usage: lfmtune.ps1 -Lfm <path>
param(
  [Parameter(Mandatory=$true)][string]$Lfm
)

$ErrorActionPreference = 'Stop'
$lines = [System.Collections.Generic.List[string]]::new([System.IO.File]::ReadAllLines($Lfm))

$hint = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -notmatch '^(\s*)object (F\w+): TLabel$') { continue }
  # FHint is the named hint of the card template. Some forms carry the same row
  # under an anonymous name (FCard2Ctl10 and friends), so the shape decides as
  # well: a wide label pinned to the left edge, sitting right under the buttons.
  $name = $Matches[2]
  $topAt = -1; $top = -1; $left = -1; $width = 0
  for ($j = $i + 1; $j -lt [Math]::Min($i + 14, $lines.Count); $j++) {
    if ($lines[$j] -match '^\s+object ') { break }
    if ($lines[$j] -match '^\s+Top = (\d+)$') { $top = [int]$Matches[1]; $topAt = $j }
    if ($lines[$j] -match '^\s+Left = (\d+)$') { $left = [int]$Matches[1] }
    if ($lines[$j] -match '^\s+Width = (\d+)$') { $width = [int]$Matches[1] }
    if ($lines[$j] -match '^\s+AutoSize = True$') { $width = 0 }
  }
  if ($topAt -lt 0) { continue }
  $named = ($name -eq 'FHint') -and ($top -lt 56)
  $shaped = ($top -ge 44) -and ($top -le 55) -and ($left -eq 0) -and ($width -ge 400)
  if ($named -or $shaped) {
    $lines[$topAt] = '          Top = 56'
    $hint++
  }
}

$font = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match 'object FStatVal\d: TLabel') {
    for ($j = $i + 1; $j -lt [Math]::Min($i + 24, $lines.Count); $j++) {
      if ($lines[$j] -match '^\s+object ') { break }
      if ($lines[$j] -match '^(\s+)Font.Height = -(\d+)$') {
        $h = [int]$Matches[2]
        if ($h -ge 34) { $lines[$j] = $Matches[1] + 'Font.Height = -32'; $font++ }
        break
      }
    }
  }
}

[System.IO.File]::WriteAllText($Lfm, ([string]::Join("`r`n", $lines)) + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
"lfmtune: $(Split-Path $Lfm -Leaf) hint=$hint statfont=$font"
