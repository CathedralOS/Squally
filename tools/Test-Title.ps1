$ErrorActionPreference = 'Stop'
$directory = (Resolve-Path "$PSScriptRoot/../squally/build").Path
if (-not ('TitleTest' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class TitleTest {
    delegate bool Callback(IntPtr window, IntPtr param);
    [DllImport("user32.dll")] static extern bool EnumThreadWindows(int id, Callback callback, IntPtr p);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, System.Text.StringBuilder text, int len);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint kind, IntPtr word, IntPtr data);
    public static IntPtr Find(int thread) {
        IntPtr result = IntPtr.Zero;
        EnumThreadWindows(thread, (h,p) => {
            var title = new System.Text.StringBuilder(64);
            GetWindowText(h, title, 64);
            if(title.ToString()=="Squally") result=h;
            return true;
        }, IntPtr.Zero);
        return result;
    }
}
'@
}

function Send-TitleMessage([IntPtr]$Window, [uint32]$Kind, [int]$X, [int]$Y) {
    if (![TitleTest]::PostMessage($Window, $Kind, 0, ($X + 65536 * $Y))) {
        throw 'Could not post test input to the Squally window'
    }
}

# Exercise startup failures in an isolated working directory without
# touching the user's prepared title pack.
$fixture = Join-Path $directory ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $fixture | Out-Null
try {
    foreach ($expected in 2, 7) {
        $probe = Start-Process "$directory/omega-program.exe" -WorkingDirectory $fixture -WindowStyle Hidden -PassThru
        try {
            if (!$probe.WaitForExit(5000)) { throw 'Bad pack unexpectedly opened a window' }
            if ($probe.ExitCode -ne $expected) { throw "Expected $expected, saw $($probe.ExitCode)" }
        } finally {
            if (!$probe.HasExited) { $probe.Kill(); $probe.WaitForExit() }
            $probe.Dispose()
        }
        [IO.File]::WriteAllBytes((Join-Path $fixture 'title.rgba'), [byte[]](83,81,84,49,1,0,1,0,0,0,0,0,255))
    }
} finally {
    $badPack = Join-Path $fixture 'title.rgba'
    if (Test-Path -LiteralPath $badPack) { Remove-Item -LiteralPath $badPack }
    Remove-Item -LiteralPath $fixture
}

foreach ($trip in 1,2,3) {
    $game = Start-Process "$directory/omega-program.exe" -WorkingDirectory $directory -WindowStyle Hidden -PassThru
    try {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $window = [IntPtr]::Zero
        while (!$game.HasExited -and $timer.Elapsed.TotalSeconds -lt 15 -and !$window.ToInt64()) {
            Start-Sleep -Milliseconds 50
            $game.Refresh()
            foreach ($thread in $game.Threads) {
                $window = [TitleTest]::Find($thread.Id)
                if ($window.ToInt64()) { break }
            }
        }
        if (!$window.ToInt64()) { throw "Title window unavailable, exit code $($game.ExitCode)" }
        # A press on Story Mode followed by a release on Exit must not exit.
        Send-TitleMessage $window 512 160 126
        Send-TitleMessage $window 513 160 126
        Send-TitleMessage $window 514 160 414
        Start-Sleep -Milliseconds 800
        if ($game.HasExited) { throw "Exited on mismatched click, code $($game.ExitCode)" }
        # Opening the selector must disable the underlying title buttons.
        # Each trip tests a different activation and return path.

        if ($trip -eq 1) {
            Send-TitleMessage $window 513 160 126
            Send-TitleMessage $window 514 160 126
        } else {
            $key = if ($trip -eq 2) { 13 } else { 32 }
            if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Key event failed' }
        }
        Send-TitleMessage $window 513 160 414
        Send-TitleMessage $window 514 160 414
        Start-Sleep -Milliseconds 450
        if ($game.HasExited) { throw "Title controls active behind selector on trip $trip" }
        # Each slot enters the level. Escape must return to the selector,
        # where the title Exit button must still be inactive.
        $y = 174 + 96 * ($trip - 1)
        Send-TitleMessage $window 513 480 $y
        Send-TitleMessage $window 514 480 $y
        Start-Sleep -Milliseconds 240
        if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Right key failed' }
        Start-Sleep -Milliseconds 300
        if (![TitleTest]::PostMessage($window, 256, 32, 0)) { throw 'Jump failed' }
        Start-Sleep -Milliseconds 250
        if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Right release failed' }
        if (![TitleTest]::PostMessage($window, 256, 27, 0)) { throw 'Map Escape failed' }
        Send-TitleMessage $window 513 160 414
        Send-TitleMessage $window 514 160 414
        Start-Sleep -Milliseconds 400
        if ($game.HasExited) { throw "Map round trip failed for slot $trip" }
        if ($trip -eq 1) {
            Send-TitleMessage $window 513 480 480
            Send-TitleMessage $window 514 480 480
        } elseif ($trip -eq 2) {
            Send-TitleMessage $window 513 770 86
            Send-TitleMessage $window 514 770 86
        } elseif (![TitleTest]::PostMessage($window, 256, 27, 0)) {
            throw 'Escape event failed'
        }
        Start-Sleep -Milliseconds 300
        if ($game.HasExited) { throw "Selector closed the game on trip $trip" }
        Send-TitleMessage $window 513 160 414
        Send-TitleMessage $window 514 160 414
        if (!$game.WaitForExit(10000)) { throw 'Exit button failed to close the window' }
        if ($game.ExitCode -ne 0) { throw "Squally exited with code $($game.ExitCode)" }
        Write-Output "Menu trip $trip and Exit click passed"
    } finally {
        if (!$game.HasExited) { $game.Kill(); $game.WaitForExit() }
        $game.Dispose()
    }
}
