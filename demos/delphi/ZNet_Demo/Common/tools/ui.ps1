Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

if (-not ('ZW' -as [type])) {
    Add-Type -Path (Join-Path $PSScriptRoot 'ZW.cs')
}

function Start-ZProcess {
    <#
        Starts an exe through a small cmd wrapper so that the process inherits
        a private environment block (the audit hook reads UI_AUDIT_LOG). WMI is
        used instead of Start-Process so the window does not steal focus.
    #>
    param(
        [Parameter(Mandatory)][string]$Exe,
        [string]$WorkDir,
        [hashtable]$Env,
        [string]$Wrapper
    )
    if (-not $WorkDir) { $WorkDir = Split-Path -Parent $Exe }

    if ($Env -and $Env.Count -gt 0) {
        if (-not $Wrapper) { $Wrapper = Join-Path $env:TEMP ("znet_launch_" + [guid]::NewGuid().ToString('N') + '.cmd') }
        $lines = @('@echo off')
        foreach ($k in $Env.Keys) { $lines += "set $k=$($Env[$k])" }
        $lines += "start `"`" `"$Exe`""
        Set-Content -LiteralPath $Wrapper -Value $lines -Encoding ASCII
        $cmd = "cmd.exe /c `"`"$Wrapper`"`""
    } else {
        $cmd = "`"$Exe`""
    }

    $wmi = [wmiclass]'Win32_Process'
    $res = $wmi.Create($cmd, $WorkDir, $null)
    if ($res.ReturnValue -ne 0) { throw "Win32_Process.Create failed: $($res.ReturnValue)" }
    [pscustomobject]@{
        WrapperPid = [int]$res.ProcessId
        ExeName    = [IO.Path]::GetFileNameWithoutExtension($Exe)
        Wrapper    = $Wrapper
    }
}

function Wait-ZProcessId {
    <# Finds the newest process with this base name, started at or after $Since. #>
    param([string]$Name, [datetime]$Since, [int]$TimeoutSec = 15)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    do {
        $p = Get-Process -Name $Name -ErrorAction SilentlyContinue |
            Where-Object { $_.StartTime -ge $Since.AddSeconds(-2) } |
            Sort-Object StartTime -Descending | Select-Object -First 1
        if ($p) { return $p }
        Start-Sleep -Milliseconds 250
    } while ((Get-Date) -lt $deadline)
    return $null
}

function Wait-ZWindow {
    <#
        Waits for the real main window. VCL creates an empty top level window
        before the form is built, so a handle alone is not enough: require a
        caption or at least one button.
    #>
    param([uint32]$ProcessId, [int]$TimeoutSec = 20)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    do {
        $h = [ZW]::MainWindow($ProcessId)
        if ($h -ne [IntPtr]::Zero) {
            if (([ZW]::Text($h)) -ne '' -or ([ZW]::Buttons($h)).Count -gt 0) { return $h }
        }
        Start-Sleep -Milliseconds 300
    } while ((Get-Date) -lt $deadline)
    return [IntPtr]::Zero
}

function Save-ZShot {
    param([IntPtr]$Hwnd, [string]$Path)
    $r = New-Object ZW+RECT
    [void][ZW]::GetWindowRect($Hwnd, [ref]$r)
    $w = [Math]::Max(1, $r.Right - $r.Left); $h = [Math]::Max(1, $r.Bottom - $r.Top)
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $dc = $g.GetHdc()
    try { [void][ZW]::PrintWindow($Hwnd, $dc, 2) } finally { $g.ReleaseHdc($dc); $g.Dispose() }
    $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    "$w x $h"
}

function Get-ZMemo {
    <#
        Text of the biggest TMemo in a window. VCL does not expose a UIA tree
        for its controls, but every TMemo has its own HWND whose UIA Name is
        the whole text.
    #>
    param([IntPtr]$Hwnd)
    $memos = [ZW]::Children($Hwnd) | Where-Object { [ZW]::Class($_) -eq 'TMemo' }
    $best = ''; $bestLen = -1
    foreach ($m in $memos) {
        $n = [System.Windows.Automation.AutomationElement]::FromHandle($m).Current.Name
        if ($n -and $n.Length -gt $bestLen) { $bestLen = $n.Length; $best = $n }
    }
    return $best
}

function Get-ZMemoAll {
    <#
        Text of every TMemo in a window, joined. 1402/1403 and friends keep two
        panes: a verbatim library-status stream and the demo log. Reading only
        the biggest one picks up engine chatter and misses the demo's own lines.
    #>
    param([IntPtr]$Hwnd)
    $parts = @()
    foreach ($m in ([ZW]::Children($Hwnd) | Where-Object { [ZW]::Class($_) -eq 'TMemo' })) {
        $n = [System.Windows.Automation.AutomationElement]::FromHandle($m).Current.Name
        if ($n) { $parts += $n }
    }
    return ($parts -join "`r`n")
}

function Find-ZButton {
    <#
        Matches a button by its caption: exact first, then contains. $Exclude is
        a '|' separated list (e.g. '停止|断开') and wins over any match.
    #>
    param([IntPtr]$Hwnd, [string]$Text, [string]$Exclude)
    $all = [ZW]::Buttons($Hwnd)
    if ($all.Count -eq 0) { return [IntPtr]::Zero }
    $words = @()
    if ($Exclude) { $words = $Exclude -split '\|' | Where-Object { $_ } }

    $caps = $all | ForEach-Object { [pscustomobject]@{ H = $_; T = [ZW]::Text($_) } }
    $caps = $caps | Where-Object {
        $t = $_.T
        -not ($words | Where-Object { $t -like "*$_*" })
    }

    $hit = $caps | Where-Object { $_.T -eq $Text } | Select-Object -First 1
    if (-not $hit) { $hit = $caps | Where-Object { $_.T -like "*$Text*" } | Select-Object -First 1 }
    if ($hit) { return $hit.H }
    return [IntPtr]::Zero
}

function Find-ZButtonSmart {
    <# Find-ZButton, then a caption regex fallback for demos whose wording varies. #>
    param([IntPtr]$Hwnd, [string]$Text, [string]$Exclude, [string]$Fallback)
    $b = Find-ZButton -Hwnd $Hwnd -Text $Text -Exclude $Exclude
    if ($b -ne [IntPtr]::Zero) { return $b }
    if ($Fallback) {
        foreach ($h in [ZW]::Buttons($Hwnd)) {
            $t = [ZW]::Text($h)
            if ($t -match $Fallback -and (-not $Exclude -or $t -notmatch $Exclude)) { return $h }
        }
    }
    return [IntPtr]::Zero
}

function Close-ZWindow {
    param([IntPtr]$Hwnd, [int]$TimeoutSec = 8)
    [void][ZW]::PostMessage($Hwnd, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)   # WM_CLOSE
    Start-Sleep -Milliseconds 400
}

function Stop-ZProcess {
    param([int]$ProcessId)
    $p = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
    if ($p) { Stop-Process -Id $ProcessId -Force -ErrorAction SilentlyContinue }
}
