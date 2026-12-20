<#
  dfm2lfm.ps1 - rewrite a Delphi text .dfm into a Lazarus .lfm.

  This is a *format* translator, not a demo generator: it only renames the
  properties LCL spells differently and drops the ones LCL does not have. Every
  ported form is still read, built and run by hand afterwards.

  Rules, all line based so collections, string lists and binary blobs pass
  through untouched:

    Margins.<Side> = n      ->  BorderSpacing.<Side> = n   (LCL has no Margins)
    removed entirely        ->  AlignWithMargins, OldCreateOrder, PixelsPerInch,
                                WantReturns, Font.Charset, Ctl3D, ParentCtl3D,
                                ParentDoubleBuffered, DesignSize, TextHeight,
                                ExplicitLeft, ExplicitTop, ExplicitWidth,
                                ExplicitHeight
    added                   ->  LCLVersion = '4.8.0.0' right after the form's
                                own properties, which is where the IDE puts it

  Usage: .\dfm2lfm.ps1 -Source <in.dfm> -Target <out.lfm>
  Exit code 0 on success; the console lists every edit so the result can be
  reviewed instead of trusted.
#>
param(
  [Parameter(Mandatory = $true)][string]$Source,
  [Parameter(Mandatory = $true)][string]$Target
)

$drop = 'AlignWithMargins', 'OldCreateOrder', 'PixelsPerInch', 'WantReturns',
        'Font.Charset', 'Ctl3D', 'ParentCtl3D', 'ParentDoubleBuffered',
        'DesignSize', 'TextHeight', 'ExplicitLeft', 'ExplicitTop',
        'ExplicitWidth', 'ExplicitHeight'

$lines = Get-Content -LiteralPath $Source -Encoding Default
$out = New-Object System.Collections.Generic.List[string]
$renamed = 0
$emptied = 0
$removed = 0
$formDepth = -1
$depth = 0
$lclDone = $false

for ($i = 0; $i -lt $lines.Count; $i++) {
  $line = $lines[$i]

  if ($line -match '^\s*(object|inherited|inline)\s+\w+\s*:\s*\w+') {
    $depth++
    if ($depth -eq 1) { $formDepth = 1 }
    # Keep the indentation, normalise only the keyword: LCL writes "object",
    # while a designer-produced .dfm may say "inherited" or "inline".
    $line = $line -replace '^(\s*)(object|inherited|inline)\s+', '$1object '
    $out.Add($line)
    continue
  }
  if ($line -match '^\s*end\s*$') {
    $depth--
    $out.Add($line)
    continue
  }

  if ($line -match '^(\s*)Margins\.(Left|Top|Right|Bottom)(\s*=\s*)(.*)$') {
    $out.Add($Matches[1] + 'BorderSpacing.' + $Matches[2] + $Matches[3] + $Matches[4])
    $renamed++
    continue
  }

  # The generator wrote '''''' for "empty, filled at runtime" - six quotes encode
  # the two character string '' in DFM syntax. Left as is, the label would read
  # two apostrophes on screen, so it becomes a genuinely empty caption here.
  if ($line -match "^(\s*Caption\s*=\s*)''''''$") {
    $out.Add($Matches[1] + "''")
    $emptied++
    continue
  }

  $name = $null
  if ($line -match '^(\s*)([A-Za-z][A-Za-z0-9_.]*)(\s*=\s*)(.*)$') { $name = $Matches[2] }
  if ($name -and ($drop -contains $name)) {
    $removed++
    continue
  }

  $out.Add($line)
}

# The form's own property block ends at the first child object. Dropping a
# property there means the walk above cannot see that boundary, so the version
# tag is inserted in a second pass instead of inline.
$childAt = -1
for ($i = 1; $i -lt $out.Count; $i++) {
  if ($out[$i] -match '^\s*object\s+') { $childAt = $i; break }
}
if ($childAt -lt 1) {
  Write-Error "No child object found in $Source"
  exit 1
}
$indent = '  '
if ($out[$childAt - 1] -match '^(\s*)') { $indent = $Matches[1] }
$out.Insert($childAt, $indent + "LCLVersion = '4.8.0.0'")
$lclDone = $true

if (-not $lclDone) {
  Write-Error "No form-level property block found in $Source"
  exit 1
}

# CRLF, no BOM: FPC reads the file, Lazarus writes it back the same way.
$text = ($out -join "`r`n") + "`r`n"
[System.IO.File]::WriteAllText($Target, $text, (New-Object System.Text.UTF8Encoding($false)))

"converted : $Target"
"renamed   : $renamed Margins.* -> BorderSpacing.*"
"removed   : $removed properties LCL does not define"
"emptied   : $emptied captions that encoded two apostrophes"
