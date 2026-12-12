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

function Send-TitleClick([IntPtr]$Window, [int]$X, [int]$Y) {
    Send-TitleMessage $Window 513 $X $Y
    Send-TitleMessage $Window 514 $X $Y
}

# Exercise startup failures in an isolated working directory without
# touching the user's prepared title pack.
# Omega counts nested build files toward its source-root byte limit.
# Keep the second copy of the maps outside the checkout while the suite runs.
$fixture = Join-Path ([IO.Path]::GetTempPath()) ("Squally-test-" + [guid]::NewGuid().ToString())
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

# Run real saves only against copies of the packs in a disposable directory.
New-Item -ItemType Directory -Path $fixture | Out-Null
try {
    foreach ($pack in 'title.rgba','save-select.rgba','squally.sqa','dummy.sqa','orc.sqa','troll.sqa','guano.sqa','zone-1-0.sqm','zone-1-1.sqm','zone-1-2.sqm','zone-1-3.sqm','mages-guild.sqm','gauntlet-entrance.sqm','gauntlet-1.sqm','gauntlet-2.sqm','gauntlet-3.sqm','gauntlet-4.sqm','mages-prison.sqm','elbridge.sqm') {
        Copy-Item -LiteralPath (Join-Path $directory $pack) -Destination $fixture
    }
    $first = Join-Path $fixture 'omega-1.sqp'
    foreach ($trip in 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91) {
        if ($trip -eq 86) {
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,54,245,19,10,236,251,4,151,104,0,255,246,9))
        }
        if ($trip -eq 87) {
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,55,245,19,10,236,251,4,151,104,0,255,246,9,7,248))
        }
        if ($trip -in 82,83) {
            # X 4480 at Lycan, before and after recruiting Guano.
            $flags = if ($trip -eq 82) { 54 } else { 246 }
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,54,128,17,127,238,251,4,151,104,0,255,$flags,(255-$flags)))
        }
        if ($trip -eq 76) {
            # X 7740 in the explain-door trigger after defeating the troll.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,54,60,30,195,225,251,4,159,96,0,255,62,193))
        }
        if ($trip -in 73,74) {
            # X 2650, key presented, Merlin has left, troll alive.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,54,90,10,165,245,251,4,159,96,0,255,30,225))
        }
        if ($trip -in 66,67,71) {
            # Guild prison door at X 3762. Exercise both SQP5 award paths.
            $result = switch ($trip) { 66 { 1 } 67 { 2 } 71 { 3 } }
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,53,178,14,77,241,251,4,159,96,0,255,$result,(255-$result)))
        }
        if ($trip -eq 62) {
            # Sarude after his introduction, without any fixed lessons.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,51,64,6,191,249,251,4,191,64))
        }
        if ($trip -eq 64) {
            # All four lessons complete, Sarude's introduction preserved.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,52,64,6,191,249,251,4,191,64,85,170))
        }
        if ($trip -eq 58) {
            # X 1870 inside the locked exit of the last room.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,52,78,7,177,248,251,4,223,32,53,202))
        }
        if ($trip -eq 59) {
            # X 1250 beside Igneus.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,52,226,4,29,251,251,4,223,32,53,202))
        }
        if ($trip -eq 54) {
            # X 1250 beside Necron. The first two lessons are complete.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,52,226,4,29,251,251,4,223,32,13,242))
        }
        if ($trip -eq 50) {
            # X 1250 beside Aster, with Alder defeated.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,52,226,4,29,251,251,4,223,32,3,252))
        }
        if ($trip -eq 45) {
            # X 1340 by Alder. Sarude is complete and the next portal is locked.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,51,60,5,195,250,251,4,223,32))
        }
        if ($trip -eq 38) {
            # X 1900, at the guild stairs after Marcel's welcome.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,51,108,7,147,248,251,4,31,224))
        }
        if ($trip -eq 40) {
            # X 2267, at the closed portal without speaking to either mage.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,51,219,8,36,247,251,4,47,208))
        }
        if ($trip -eq 41) {
            # X 1600, next to Sarude. Marcel's welcome is skippable.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,51,64,6,191,249,251,4,47,208))
        }
        if ($trip -eq 34) {
            # X 1300, just left of Marcel with all earlier quest and stone flags.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,51,20,5,235,250,251,4,15,240))
        }
        if ($trip -eq 30) {
            # Outside the guild with all three forest checkpoints.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,51,41,11,214,244,251,4,7,248))
        }
        if ($trip -eq 27) {
            # X 1170, just west of the guild life stone.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,51,146,4,109,251,251,4,3,252))
        }
        if ($trip -eq 24 -or $trip -eq 26) {
            # X 8430 at the orc with the ridge stone and dummy victory.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,238,32,17,223,251,4))
        }
        if ($trip -in 22,23) {
            # Start before the swings or under the longest ceiling swing.
            $x = if ($trip -eq 22) { 1580 } else { 2820 }
            $lo = $x % 256
            $hi = $x -shr 8
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,$lo,$hi,(255-$lo),(255-$hi),123,132))
        }
        if ($trip -eq 18) {
            # X 11520 with the east exit unlocked. Trip 19 returns from Zone 1-2.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,0,45,255,210,59,196))
        }
        if ($trip -eq 20) {
            # X 6300 before the life stone. Trip 21 recalls after the drop.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,156,24,99,231,123,132))
        }
        if ($trip -eq 16) {
            # X 9630, second stone, Scrappy and corridor warning.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,158,37,97,218,27,228))
        }
        if ($trip -eq 14 -or $trip -eq 15) {
            # A party with the first life stone, inside the tutorial trigger or in the first hazard.
            $x = if ($trip -eq 14) { 2290 } else { 3465 }
            $lo = $x % 256
            $hi = $x -shr 8
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,$lo,$hi,(255-$lo),(255-$hi),7,248))
        }
        if ($trip -eq 11) {
            # X 960 is just outside the first life stone.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,192,3,63,252,3,252))
        }
        if ($trip -eq 13) {
            # X 8000 is inside the second stone with the first checkpoint set.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,64,31,191,224,7,248))
        }
        if ($trip -eq 9) {
            # Recruited Scrappy, X 7920, immediately before the east edge.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,50,240,30,15,225,1,254))
        }
        if ($trip -eq 7) {
            # SQP1 at logical X 4340, inside the TMX meet-scrappy trigger.
            [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,49,244,16,11,239))
        }
        if ($trip -eq 5) {
            $badSlot = Join-Path $fixture 'omega-2.sqp'
            [IO.File]::WriteAllBytes($badSlot, [byte[]](83,81,80,49,128,0,1,2))
        }
        $game = Start-Process "$directory/omega-program.exe" -WorkingDirectory $fixture -WindowStyle Hidden -PassThru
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
            if ($trip -ge 86) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 450
                if ($trip -le 89) {
                    if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Elbridge door failed' }
                    Start-Sleep -Milliseconds 550
                } else {
                    if (![TitleTest]::PostMessage($window,256,68,0)) { throw 'Walk east failed' }
                    if ($trip -eq 90) {
                        $limit = [DateTime]::UtcNow.AddSeconds(9)
                        do {
                            Start-Sleep -Milliseconds 100
                            $auto = [IO.File]::ReadAllBytes($first)
                        } until ($auto[16] -eq 231 -or [DateTime]::UtcNow -gt $limit)
                        if ([BitConverter]::ToUInt16($auto,4) -ne 2384) { throw 'Missing Elbridge life stone autosave' }
                    }
                    Start-Sleep -Milliseconds 740
                    if (![TitleTest]::PostMessage($window,257,68,0)) { throw 'Stop walking failed' }
                    if (![TitleTest]::PostMessage($window,256,82,0)) { throw 'Recall to Elbridge stone failed' }
                    Start-Sleep -Milliseconds 500
                }
                $at = switch ($trip) { 86 { 5109 } 87 { 237 } 88 { 5109 } 89 { 237 } default { 2384 } }
                $state = switch ($trip) { 87 { 167 } 88 { 39 } 89 { 167 } default { 231 } }
                $auto = [IO.File]::ReadAllBytes($first)
                if ($trip -gt 86 -and ($auto[16] -ne $state -or [BitConverter]::ToUInt16($auto,4) -ne $at)) {
                    throw "Elbridge autosave failed on $trip with $auto"
                }
                if (![TitleTest]::PostMessage($window,16,0,0)) { throw 'Close Elbridge failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Elbridge exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                if ([BitConverter]::ToUInt16($saved,4) -ne $at -or
                    ($trip -eq 86 -and $saved.Length -ne 16) -or
                    ($trip -gt 86 -and ($saved.Length -ne 18 -or $saved[3] -ne 56 -or $saved[16] -ne $state -or $saved[17] -ne 255-$state))) {
                    throw "Unexpected Elbridge save on $trip with $saved"
                }
                Write-Output "Elbridge trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 82) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 450
                $target = 556 + 65536 * 374
                if ($trip -eq 83) {
                    Send-TitleClick $window 556 374
                    if (![TitleTest]::PostMessage($window,514,4,120)) { throw 'Missed click failed' }
                    Start-Sleep -Milliseconds 650
                    if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Guard dialogue failed' }
                    Start-Sleep -Milliseconds 150
                }
                if (![TitleTest]::PostMessage($window,514,4,$target)) { throw 'Guard click failed' }
                Start-Sleep -Milliseconds 1100
                if ($trip -eq 83) {
                    foreach ($key in 13,32) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Advance dialogue failed' }
                        Start-Sleep -Milliseconds 150
                    }
                }
                if ($trip -eq 84) {
                    $auto = [IO.File]::ReadAllBytes($first)
                    if ($auto.Length -ne 18) { throw 'Missing town key autosave' }
                    $reward = $auto[16]
                }
                if (![TitleTest]::PostMessage($window,16,0,0)) { throw 'Close guard failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Guard exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                if ([BitConverter]::ToUInt16($saved,4) -ne 4480) { throw 'Unexpected guard position' }
                if ($trip -lt 84) {
                    if ($saved.Length -ne 16 -or $saved[14] -ne $flags) { throw "Unexpected loot on $trip" }
                } elseif ($saved.Length -ne 18 -or $saved[3] -ne 55 -or $saved[16] -ne $reward -or
                    $reward -lt 1 -or $reward -gt 24 -or $saved[17] -ne 255-$reward) { throw "Invalid loot on $trip" }
                Write-Output "Town guard trip $trip passed"
                continue
            }
            if ($trip -ge 76) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if ($trip -eq 80) {
                    # Walk from the rescued cell to the west boundary, then
                    # step into the exit. A replayed fight would stop the walk.
                    if (![TitleTest]::PostMessage($window,256,65,0)) { throw 'Walk to prison exit failed' }
                    Start-Sleep -Milliseconds 13900
                    if (![TitleTest]::PostMessage($window,257,65,0)) { throw 'Stop at prison wall failed' }
                    if (![TitleTest]::PostMessage($window,256,68,0)) { throw 'Approach exit failed' }
                    Start-Sleep -Milliseconds 330
                    if (![TitleTest]::PostMessage($window,257,68,0)) { throw 'Stop at exit failed' }
                    Start-Sleep -Milliseconds 160
                }
                $keys = switch ($trip) {
                    76 { 13,13 }
                    77 { 13,32,13,32,13 }
                    78 { 9,50,27,9,51,13 }
                    79 { 9,50,13 }
                    default { 86 }
                }
                foreach ($key in $keys) {
                    if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Guano input failed' }
                    Start-Sleep -Milliseconds 85
                }
                if ($trip -eq 78) { Start-Sleep -Milliseconds 6500 }
                if ($trip -eq 79) {
                    # Four checks at 1.5 s each, then five seconds to raise the gate.
                    Start-Sleep -Milliseconds 11700
                    foreach ($key in 13,32,13,32) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Recruit Guano failed' }
                        Start-Sleep -Milliseconds 100
                    }
                }
                Start-Sleep -Milliseconds 400
                $expected = switch ($trip) { 76 { 62 } 77 { 126 } 78 { 126 } 80 { 246 } default { 254 } }
                if ($trip -in 77,79 -and ([IO.File]::ReadAllBytes($first))[14] -ne $expected) { throw "Guano autosave failed on $trip" }
                if (![TitleTest]::PostMessage($window,16,0,0)) { throw 'Close rescue failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Rescue exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                $position = switch ($trip) { 80 { 3762 } 81 { 275 } default { 7740 } }
                if ($saved.Length -ne 16 -or $saved[14] -ne $expected -or $saved[15] -ne 255-$expected -or $at -ne $position) {
                    throw "Rescue trip $trip failed at X=$at with flags $($saved[14])"
                }
                Write-Output "Rescue trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 73) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 450
                if ($trip -eq 75) {
                    if (![TitleTest]::PostMessage($window,256,68,0)) { throw 'Prison walk failed' }
                    Start-Sleep -Milliseconds 1550
                    if (![TitleTest]::PostMessage($window,257,68,0)) { throw 'Prison stop failed' }
                } elseif ($trip -eq 73) {
                    foreach ($turn in 1..4) {
                        if (![TitleTest]::PostMessage($window,256,32,0)) { throw 'Troll turn failed' }
                        Start-Sleep -Milliseconds 1500
                    }
                    Start-Sleep -Milliseconds 1800
                } else {
                    # Reverse Fortitude, then change the flask independently.
                    foreach ($key in 9,65,68,68,13,32) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Fortitude edit failed' }
                        Start-Sleep -Milliseconds 50
                    }
                    foreach ($turn in 2,3) {
                        Start-Sleep -Milliseconds 1400
                        if (![TitleTest]::PostMessage($window,256,32,0)) { throw 'Troll strike failed' }
                    }
                    Start-Sleep -Milliseconds 750
                    foreach ($key in 9,68,69,67,13) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Prison flask edit failed' }
                        Start-Sleep -Milliseconds 50
                    }
                    Start-Sleep -Milliseconds 4900
                    foreach ($turn in 4,5) {
                        if (![TitleTest]::PostMessage($window,256,32,0)) { throw 'Final strike failed' }
                        Start-Sleep -Milliseconds 1450
                    }
                    $auto = [IO.File]::ReadAllBytes($first)
                    if ($auto[14] -ne 62) { throw 'Troll victory did not autosave' }
                }
                if (![TitleTest]::PostMessage($window,16,0,0)) { throw 'Close troll fight failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Troll exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                $expected = if ($trip -eq 73) { 30 } else { 62 }
                if ($saved.Length -ne 16 -or $saved[14] -ne $expected -or $saved[15] -ne 255-$expected -or
                    ($trip -eq 73 -and $at -ne 275) -or ($trip -eq 74 -and $at -ne 2650) -or
                    ($trip -eq 75 -and $at -lt 3300)) { throw "Troll trip $trip failed at X=$at" }
                Write-Output "Troll trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 66) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if (![TitleTest]::PostMessage($window,256,73,0)) { throw 'Inspect guild rewards failed' }
                Start-Sleep -Milliseconds 120
                if (![TitleTest]::PostMessage($window,257,73,0)) { throw 'Hide guild rewards failed' }
                if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Prison door input failed' }
                Start-Sleep -Milliseconds 350
                if ($trip -in 67,71) {
                    $auto = [IO.File]::ReadAllBytes($first)
                    if ($auto.Length -ne 16 -or $auto[3] -ne 54 -or $auto[14] -ne (4+$result)) { throw "Key presentation failed on trip $trip" }
                    if (![TitleTest]::PostMessage($window,256,86,1073741824)) { throw 'Repeat V failed' }
                    Start-Sleep -Milliseconds 200
                    if ($trip -eq 71) {
                        if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Prison entry failed' }
                        Start-Sleep -Milliseconds 400
                    }
                }
                if ($trip -in 68,72) {
                    # V during the warning cannot return to the hall. Trip 72
                    # restarts a visit interrupted before Merlin reached the marker.
                    if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Test locked prison exit failed' }
                    $deadline = [DateTime]::UtcNow.AddSeconds(7)
                    $flag = if ($trip -eq 68) { 30 } else { 31 }
                    do {
                        Start-Sleep -Milliseconds 100
                        $auto = [IO.File]::ReadAllBytes($first)
                    } until ($auto[14] -eq $flag -or [DateTime]::UtcNow -ge $deadline)
                    if ($auto[14] -ne $flag) { throw 'Merlin warning did not autosave in prison' }
                    if ($trip -eq 72) {
                        Start-Sleep -Milliseconds 4700
                        if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Leave after Merlin failed' }
                        Start-Sleep -Milliseconds 400
                    }
                }
                if (![TitleTest]::PostMessage($window,16,0,0)) { throw 'Close prison failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Prison exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $expected = switch ($trip) { 66 { 1 } 67 { 6 } 68 { 30 } 69 { 22 } 70 { 30 } 71 { 15 } 72 { 23 } }
                $at = $saved[4]+256*$saved[5]
                $spawn = if ($expected -band 8) { 275 } else { 3762 }
                if ($saved.Length -ne 16 -or $saved[14] -ne $expected -or $saved[15] -ne 255-$expected -or
                    $saved[10] -ne 159 -or $at -ne $spawn) { throw "Prison trip $trip failed at X=$at, flags $($saved[14])" }
                Write-Output "Prison trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 62) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Challenge Sarude failed' }
                Start-Sleep -Milliseconds 200
                if ($trip -ge 64) { Send-TitleClick $window 480 250; Send-TitleClick $window 480 250 }
                Send-TitleClick $window 285 470
                Send-TitleClick $window 815 440
                $expected = if ($trip -in 62,64) { 1 } else { 2 }
                # Pass without playing. Space keeps the hand or advances the round.
                $deadline = [DateTime]::UtcNow.AddSeconds(14)
                do {
                    foreach ($key in 80,32) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Pass to Sarude failed' }
                        Start-Sleep -Milliseconds 110
                    }
                    $auto = [IO.File]::ReadAllBytes($first)
                } until (($auto.Length -eq 16 -and $auto[14] -eq $expected) -or [DateTime]::UtcNow -ge $deadline)
                if ($auto.Length -ne 16 -or $auto[14] -ne $expected) { throw "Sarude trip $trip did not autosave" }
                if ($expected -eq 2) {
                    foreach ($page in 1..6) {
                        if (![TitleTest]::PostMessage($window,256,13,0)) { throw 'Sarude outro failed' }
                        Start-Sleep -Milliseconds 75
                    }
                }
                if (![TitleTest]::PostMessage($window,16,0,0)) { throw 'Close Sarude failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Sarude exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $wins = if ($trip -ge 64) { 85 } else { 0 }
                if ($saved.Length -ne 16 -or $saved[3] -ne 53 -or $saved[10] -ne 191 -or
                    $saved[12] -ne $wins -or $saved[13] -ne 255-$wins -or $saved[14] -ne $expected -or $saved[15] -ne 255-$expected) {
                    throw "Sarude progress mismatch on trip $trip"
                }
                Write-Output "Sarude trip $trip passed with result $expected"
                continue
            }
            if ($trip -ge 45) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if ($trip -in 45,46,47,50,51,54,55,58,59,60) {
                    if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Challenge failed' }
                    Start-Sleep -Milliseconds 200
                }
                if ($trip -eq 45) {
                    # Finish the lesson, stage a card, cancel it and try to walk.
                    foreach ($key in 13,13,13,13,13,13,13,49,27,68) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Lesson failed' }
                        Start-Sleep -Milliseconds 45
                    }
                }
                if ($trip -eq 46) {
                    # Play one card, then pass with the lower total.
                    foreach ($key in 83,50,13,80) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Pass failed' }
                        Start-Sleep -Milliseconds 60
                    }
                }
                if ($trip -eq 47) {
                    # Lose, retry, play binary with the mouse and finish with the keyboard.
                    foreach ($key in 83,80,13) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Retry failed' }
                        Start-Sleep -Milliseconds 60
                    }
                    Send-TitleClick $window 375 482
                    Send-TitleClick $window 435 238
                    foreach ($key in 51,13,50,13,80) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Claim failed' }
                        Start-Sleep -Milliseconds 65
                    }
                    Start-Sleep -Milliseconds 450
                    $auto = [IO.File]::ReadAllBytes($first)
                    if ($auto.Length -ne 14 -or $auto[12] -ne 1) { throw 'No Hexus victory autosave' }
                }
                if ($trip -eq 50) {
                    # Spend 15 early and draw the last round.
                    foreach ($key in 13,13,13,50,13,13,80) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Draw failed' }
                        Start-Sleep -Milliseconds 60
                    }
                }
                if ($trip -eq 51) {
                    # Draw, retry and use Last Stand to save 15 for the final round.
                    foreach ($key in 83,50,13,13,80,13,80,13) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Last stand failed' }
                        Start-Sleep -Milliseconds 60
                    }
                    Send-TitleClick $window 480 480
                    Send-TitleClick $window 420 310
                    Send-TitleClick $window 810 440
                    Start-Sleep -Milliseconds 450
                    $auto = [IO.File]::ReadAllBytes($first)
                    if ($auto.Length -ne 14 -or $auto[12] -ne 7) { throw 'No Aster victory autosave' }
                }
                if ($trip -in 54,55) {
                    # Spend Binary 14 too early. The last round is lost to Decimal 8.
                    foreach ($key in 13,13,13,49,13,13,80) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Necron play failed' }
                        Start-Sleep -Milliseconds 60
                    }
                }
                if ($trip -eq 55) {
                    foreach ($key in 13,80,13) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'Surrender failed' }
                        Start-Sleep -Milliseconds 60
                    }
                    Send-TitleClick $window 375 480
                    Send-TitleClick $window 420 238
                    Send-TitleClick $window 810 440
                    Start-Sleep -Milliseconds 450
                    $auto = [IO.File]::ReadAllBytes($first)
                    if ($auto.Length -ne 14 -or $auto[12] -ne 29) { throw 'No Necron victory autosave' }
                }
                if ($trip -in 59,60) {
                    # Copy 2 onto 15 and lose 2 to 3.
                    foreach ($key in 13,50,50,52,80) {
                        if (![TitleTest]::PostMessage($window,256,$key,0)) { throw 'MOV input failed' }
                        Start-Sleep -Milliseconds 65
                    }
                }
                if ($trip -eq 60) {
                    # Retry and copy 0 onto 15 with the mouse.
                    Send-TitleClick $window 810 440
                    Send-TitleClick $window 480 480
                    Send-TitleClick $window 470 310
                    Send-TitleClick $window 516 106
                    Send-TitleClick $window 810 440
                    Start-Sleep -Milliseconds 450
                    $auto = [IO.File]::ReadAllBytes($first)
                    if ($auto.Length -ne 14 -or $auto[12] -ne 117) { throw 'No Igneus victory autosave' }
                }
                if ($trip -in 48,52,56,61) {
                    if (![TitleTest]::PostMessage($window,256,68,0)) { throw 'Portal walk failed' }
                    Start-Sleep -Milliseconds $(if ($trip -eq 61) { 1040 } elseif ($trip -in 52,56) { 1120 } else { 1160 })
                    if (![TitleTest]::PostMessage($window,257,68,0)) { throw 'Release failed' }
                    if (![TitleTest]::PostMessage($window,256,86,0)) { throw 'Portal input failed' }
                }
                if ($trip -in 49,53,57 -and ![TitleTest]::PostMessage($window,256,82,0)) { throw 'Gauntlet return failed' }
                Start-Sleep -Milliseconds 400
                if (![TitleTest]::PostMessage($window,16,0,0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Hexus exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                $spawn = @(1340,1340,1340,449,1431,1250,1250,573,1431,1250,1250,449,1431,1870,1250,1250,1431)[$trip-45]
                $events = if ($trip -in 49,53,57,61) { 191 } else { 223 }
                $challenge = @(0,0,1,3,1,3,7,13,5,13,29,53,21,53,53,117,85)[$trip-45]
                if ($saved[8] -ne 251 -or $at -ne $spawn -or $saved[10] -ne $events) { throw "Hexus trip $trip at X=$at, events $($saved[10])" }
                if ($trip -lt 47) {
                    if ($saved.Length -ne 12 -or $saved[3] -ne 51) { throw 'Unwon challenge recorded' }
                } elseif ($saved.Length -ne 14 -or $saved[3] -ne 52 -or $saved[12] -ne $challenge -or $saved[13] -ne 255-$challenge) {
                    throw 'Lost Hexus progress'
                }
                Write-Output "Hexus trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 38) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if ($trip -in 42,44) {
                    $walk = if ($trip -eq 42) { 68 } else { 65 }
                    $duration = if ($trip -eq 42) { 1110 } else { 1470 }
                    if (![TitleTest]::PostMessage($window, 256, $walk, 0)) { throw 'Gauntlet walk failed' }
                    Start-Sleep -Milliseconds $duration
                    if (![TitleTest]::PostMessage($window, 257, $walk, 0)) { throw 'Release failed' }
                }
                $key = if ($trip -eq 43) { 82 } else { 86 }
                if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Gauntlet interaction failed' }
                Start-Sleep -Milliseconds 300
                if ($trip -eq 41) {
                    foreach ($page in 1..9) {
                        if (![TitleTest]::PostMessage($window, 256, 13, 0)) { throw 'Advance failed' }
                        Start-Sleep -Milliseconds 90
                        if ($page -eq 8 -and ([IO.File]::ReadAllBytes($first))[10] -ne 47) { throw 'Quest completed too early' }
                    }
                    Start-Sleep -Milliseconds 400
                    if (([IO.File]::ReadAllBytes($first))[10] -ne 191) { throw 'Missing Sarude autosave' }
                }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Gauntlet exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                $events = @(63,31,47,191,223,191,159)[$trip-38]
                $spawn = @(549,1908,2267,1600,573,1431,1908)[$trip-38]
                if ($at -ne $spawn -or $saved.Length -ne 12 -or $saved[8] -ne 251 -or $saved[10] -ne $events -or $saved[11] -ne 255-$events) {
                    throw "Gauntlet trip $trip at X=$at with events $($saved[10]), expected $spawn and $events"
                }
                Write-Output "Gauntlet trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 34) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if (![TitleTest]::PostMessage($window, 256, 86, 0)) { throw 'Interact failed' }
                Start-Sleep -Milliseconds 150
                if ($trip -in 34,35) {
                    # A held Enter must not finish the third page.
                    foreach ($key in 13,32) {
                        if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Advance failed' }
                        Start-Sleep -Milliseconds 80
                    }
                    if (![TitleTest]::PostMessage($window, 256, 13, 1073741824)) { throw 'Repeat failed' }
                    if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Dialogue walk failed' }
                    Start-Sleep -Milliseconds 400
                    if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Release failed' }
                    if ($trip -eq 35) {
                        if (![TitleTest]::PostMessage($window, 256, 13, 0)) { throw 'Finish failed' }
                        Start-Sleep -Milliseconds 500
                        $auto = [IO.File]::ReadAllBytes($first)
                        if ($auto[10] -ne 31 -or [BitConverter]::ToUInt16($auto,4) -ne 1300) { throw 'Missing quest autosave' }
                    }
                } elseif ($trip -eq 36) {
                    # V should no longer open the conversation. Return to the moon door.
                    if (![TitleTest]::PostMessage($window, 256, 65, 0)) { throw 'Return walk failed' }
                    Start-Sleep -Milliseconds 1350
                    if (![TitleTest]::PostMessage($window, 257, 65, 0)) { throw 'Release failed' }
                }
                Start-Sleep -Milliseconds 200
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Welcome exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                $events = switch ($trip) { 34 { 15 } 37 { 23 } default { 31 } }
                if ($saved.Length -ne 12 -or $saved[8] -ne 251 -or $saved[10] -ne $events -or $saved[11] -ne 255-$events) {
                    throw "Quest progress incorrect on trip $trip at X=$at with events $($saved[10])"
                }
                if ($trip -in 34,35 -and $at -ne 1300) { throw "Moved during dialogue at X=$at" }
                if ($trip -eq 36 -and ($at -lt 372 -or $at -gt 608)) { throw "Could not walk away at X=$at" }
                if ($trip -eq 37 -and $at -ne 2857) { throw "Return to forest failed at X=$at" }
                Write-Output "Marcel trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 30) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if ($trip -eq 33) {
                    # Walk into the hall before trying V out of range.
                    if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Hall walk failed' }
                    Start-Sleep -Milliseconds 2900
                    if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Release failed' }
                }
                if (![TitleTest]::PostMessage($window, 256, 86, 0)) { throw 'Door input failed' }
                Start-Sleep -Milliseconds 400
                # A held key must not immediately take the reciprocal door.
                if (![TitleTest]::PostMessage($window, 256, 86, 1073741824)) { throw 'Door repeat failed' }
                Start-Sleep -Milliseconds 250
                if (![TitleTest]::PostMessage($window, 257, 86, 0)) { throw 'Door release failed' }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Hall exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                $events = if ($trip -eq 31) { 7 } else { 15 }
                if ($saved.Length -ne 12 -or $saved[8] -ne 251 -or $saved[10] -ne $events -or $saved[11] -ne 255-$events) {
                    throw "Guild progress lost on trip $trip at X=$at"
                }
                if ($trip -in 30,32 -and $at -ne 488) { throw "Wrong interior spawn at X=$at" }
                if ($trip -eq 31 -and $at -ne 2857) { throw "Wrong exterior spawn at X=$at" }
                if ($trip -eq 33 -and $at -lt 1650) { throw "Hall traversal failed at X=$at" }
                Write-Output "Guild trip $trip passed at X=$at"
                continue
            }
            if ($trip -in 24,25,26) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if ($trip -eq 25) {
                    if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Walk failed' }
                    Start-Sleep -Milliseconds 2850
                    if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Release failed' }
                } else {
                    if (![TitleTest]::PostMessage($window, 256, 32, 0)) { throw 'First strike failed' }
                    if ($trip -eq 24) {
                        Start-Sleep -Milliseconds 750
                        # Incorrect answer, backspace and apply dec while the flask is in flight.
                        foreach ($key in 9,83,13,8,68,69,67,13) {
                            if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Flask input failed' }
                            Start-Sleep -Milliseconds 45
                        }
                        Start-Sleep -Milliseconds 5400
                    } else {
                        # Leave the flask alone and trade turns until the party falls.
                        Start-Sleep -Milliseconds 6200
                        foreach ($turn in 1,2,3) {
                            if (![TitleTest]::PostMessage($window, 256, 32, 0)) { throw 'Turn failed' }
                            Start-Sleep -Milliseconds 1550
                        }
                        Start-Sleep -Milliseconds 1900
                    }
                }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Orc exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                if ($saved[8] -ne 251) { throw 'Lost ridge or dummy progress' }
                $events = if ($trip -eq 25) { 3 } else { 1 }
                if ($trip -eq 26) {
                    if ($saved.Length -ne 10 -or $at -ne 6630) { throw "Orc defeat failed at X=$at" }
                } elseif ($saved.Length -ne 12 -or $saved[3] -ne 51 -or $saved[10] -ne $events -or $saved[11] -ne 255-$events) {
                    throw 'Orc victory missing'
                }
                if ($trip -eq 25 -and ($at -lt 437 -or $at -gt 1150)) { throw "Failed to enter Zone 1-3 at X=$at" }
                Write-Output "Orc trip $trip passed at X=$at"
                continue
            }
            if ($trip -in 22,23) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if ($trip -eq 22) {
                    # Reject 360, cancel, change groups, edit 91 to 90, then apply 270.
                    foreach ($key in 9,51,54,48,13,27,9,39,37,57,49,8,48,13,9,50,55,48,13) {
                        if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Angle input failed' }
                        Start-Sleep -Milliseconds 40
                    }
                    Start-Sleep -Milliseconds 3000
                    if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Crossing failed' }
                    Start-Sleep -Milliseconds 5650
                    if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Release failed' }
                } else {
                    Start-Sleep -Milliseconds 9000
                }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Swing exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                if ($saved[8] -ne 123) { throw 'Lost zone progress' }
                if ($trip -eq 22 -and $at -lt 4600) { throw "Swing crossing failed at X=$at" }
                if ($trip -eq 23 -and $at -ne 440) { throw "Swing defeat failed at X=$at" }
                Write-Output "Swing trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 18) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                $key = switch ($trip) { 19 { 65 } 21 { 82 } 28 { 82 } 29 { 65 } default { 68 } }
                $duration = switch ($trip) { 18 { 600 } 19 { 1600 } 20 { 3100 } 21 { 450 } 27 { 3000 } 28 { 450 } 29 { 2600 } }
                if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Route input failed' }
                Start-Sleep -Milliseconds $duration
                if (![TitleTest]::PostMessage($window, 257, $key, 0)) { throw 'Release failed' }
                if ($trip -eq 27) {
                    $stone = [IO.File]::ReadAllBytes($first)
                    if ($stone[10] -ne 7 -or [BitConverter]::ToUInt16($stone,4) -ne 1516) { throw 'Guild autosave failed' }
                }
                if ($trip -eq 20) {
                    $stone = [IO.File]::ReadAllBytes($first)
                    if ($stone[8] -ne 251 -or [BitConverter]::ToUInt16($stone,4) -ne 6630) { throw 'Ridge autosave failed' }
                }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Route exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                $flags = switch ($trip) { 18 { 123 } 19 { 59 } default { 251 } }
                if ($saved[8] -ne $flags -or $saved[9] -ne 255-$flags) { throw "Route $trip lost progress at X=$at, flags $($saved[8])" }
                if ($trip -eq 18 -and ($at -lt 500 -or $at -gt 950)) { throw "Wrong east spawn at X=$at" }
                if ($trip -eq 19 -and ($at -lt 10300 -or $at -gt 11239)) { throw "Wrong west spawn at X=$at" }
                if ($trip -eq 20 -and $at -lt 7650) { throw "Cliff crossing failed at X=$at" }
                if ($trip -eq 21 -and $at -ne 6630) { throw "Ridge recall failed at X=$at" }
                if ($trip -ge 27) {
                    $events = if ($trip -eq 29) { 5 } else { 7 }
                    if ($saved.Length -ne 12 -or $saved[10] -ne $events -or $saved[11] -ne 255-$events) { throw 'Lost guild progress' }
                    if ($trip -eq 27 -and $at -lt 2500) { throw "Guild approach failed at X=$at" }
                    if ($trip -eq 28 -and $at -ne 1516) { throw "Guild recall failed at X=$at" }
                    if ($trip -eq 29 -and ($at -lt 8900 -or $at -gt 9730)) { throw "Wrong ridge spawn at X=$at" }
                }
                Write-Output "Forest route trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 16) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 400
                if ($trip -eq 16) {
                    # The first heal must finish before the second punch.
                    if (![TitleTest]::PostMessage($window, 256, 32, 0)) { throw 'Battle key failed' }
                    Start-Sleep -Milliseconds 4300
                    if (![TitleTest]::PostMessage($window, 256, 32, 0)) { throw 'Battle key failed' }
                    Start-Sleep -Milliseconds 800
                    foreach ($key in 9,78,13,27,9,83,85,8,85,66,13) {
                        if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Battle key failed' }
                        Start-Sleep -Milliseconds 50
                    }
                    Start-Sleep -Milliseconds 2700
                } else {
                    if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Battle key failed' }
                    Start-Sleep -Milliseconds 1600
                    if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Stop failed' }
                }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Battle exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                if ($saved[8] -ne 59 -or $saved[9] -ne 196) { throw "Victory missing on trip $trip, flags $($saved[8])" }
                if ($trip -eq 17 -and $at -lt 10300) { throw "Battle repeated after victory at X=$at" }
                Write-Output "Training trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 14) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 350
                if ($trip -eq 14) {
                    # Cancel an invalid answer, reopen, edit and submit nop.
                    foreach ($key in 9,68,13,27,9,78,79,8,79,80,13,68) {
                        if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Hacker input failed' }
                        Start-Sleep -Milliseconds 40
                    }
                    Start-Sleep -Milliseconds 6200
                    if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Stop failed' }
                } else {
                    # Without input, repeated hits deplete health and return the party.
                    Start-Sleep -Seconds 16
                }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Tutorial exit failed' }
                $saved = [IO.File]::ReadAllBytes($first)
                $at = [BitConverter]::ToUInt16($saved,4)
                $flags = if ($trip -eq 14) { 23 } else { 7 }
                if ($saved[8] -ne $flags) { throw 'Lost first checkpoint, tutorial progress or Scrappy' }
                if ($trip -eq 14 -and $at -lt 5450) { throw "Corridor crossing failed at X=$at" }
                if ($trip -eq 15 -and $at -ne 1182) { throw "Defeat failed to respawn at first stone, X=$at" }
                Write-Output "Corridor trip $trip passed at X=$at"
                continue
            }
            if ($trip -ge 11) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 300
                if ($trip -eq 11) {
                    if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Move failed' }
                    Start-Sleep -Milliseconds 350
                    if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Stop failed' }
                }
                if ($trip -ne 12) {
                    Start-Sleep -Milliseconds 250
                    $saved = [IO.File]::ReadAllBytes($first)
                    $expected = if ($trip -eq 11) { 1182 } else { 8066 }
                    $flags = if ($trip -eq 11) { 7 } else { 11 }
                    if ([BitConverter]::ToUInt16($saved,4) -ne $expected -or $saved[8] -ne $flags -or $saved[9] -ne 255-$flags) {
                        throw "Checkpoint $expected missing before window close"
                    }
                    $stamp = [IO.File]::GetLastWriteTimeUtc($first)
                    Start-Sleep -Milliseconds 300
                    if ([IO.File]::GetLastWriteTimeUtc($first) -ne $stamp) { throw 'Repeated life stone save' }
                }
                if ($trip -eq 11) {
                    if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Leave failed' }
                    Start-Sleep -Milliseconds 700
                } else {
                    if (![TitleTest]::PostMessage($window, 256, 82, 0)) { throw 'Recall failed' }
                    Start-Sleep -Milliseconds 250
                }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Life stone exit failed' }
                $after = [IO.File]::ReadAllBytes($first)
                $x = [BitConverter]::ToUInt16($after,4)
                if ($trip -eq 11 -and $x -le 1341) { throw 'Normal exit lost walking position' }
                if ($trip -eq 12 -and $x -ne 1182) { throw 'First checkpoint did not survive launch' }
                if ($trip -eq 13 -and $x -ne 8066) { throw 'Second checkpoint did not replace first' }
                Write-Output "Life stone trip $trip passed at X=$x"
                continue
            }
            if ($trip -ge 7) {
                Send-TitleClick $window 480 174
                Start-Sleep -Milliseconds 350
                if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Move failed' }
                Start-Sleep -Milliseconds 350
                if (![TitleTest]::PostMessage($window, 257, 68, 0)) { throw 'Stop failed' }
                if ($trip -eq 7) {
                    Start-Sleep -Milliseconds 1900
                    foreach ($key in 32,13,32,13,32) {
                        if (![TitleTest]::PostMessage($window, 256, $key, 0)) { throw 'Dialogue input failed' }
                        Start-Sleep -Milliseconds 140
                    }
                    Start-Sleep -Milliseconds 3500
                }
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Encounter exit failed' }
                $party = [IO.File]::ReadAllBytes($first)
                if ($trip -ge 9) {
                    $arrival = [BitConverter]::ToUInt16($party,4)
                    if ($party.Length -ne 10 -or $party[8] -ne 3 -or $party[9] -ne 252 -or $arrival -lt 204 -or $arrival -gt 1400) {
                        throw "Portal or party transfer failed at X=$arrival"
                    }
                    if ($trip -eq 9) { $previous = $arrival }
                    elseif ($arrival -le $previous) { throw 'Destination save did not resume' }
                    Write-Output "Zone 1-1 trip $trip passed at X=$arrival"
                    continue
                }
                if ($party.Length -ne 10 -or $party[3] -ne 50 -or $party[8] -ne 1 -or $party[9] -ne 254) {
                    throw 'Scrappy recruitment was lost'
                }
                $position = [BitConverter]::ToUInt16($party,4)
                if ($trip -eq 7 -and $position -ne 4340) { throw 'Moved during dialogue' }
                if ($trip -eq 8 -and $position -le 4340) { throw 'Encounter replayed on resume' }
                Write-Output "Scrappy party check $trip passed at X=$position"
                continue
            }
            if ($trip -eq 6) {
                $third = Join-Path $fixture 'omega-3.sqp'
                $original = [IO.File]::ReadAllBytes($third) -join ','
                Send-TitleClick $window 736 366
                Send-TitleClick $window 480 174 # Row behind the dialog
                Send-TitleClick $window 400 366 # Cancel
                Send-TitleClick $window 736 366
                if (![TitleTest]::PostMessage($window, 256, 27, 0)) { throw 'Dialog Escape failed' }
                Send-TitleClick $window 560 366 # Outside the dialog this enters slot three
                Start-Sleep -Milliseconds 300
                if (([IO.File]::ReadAllBytes($third) -join ',') -ne $original) { throw 'Cancel lost the slot' }
                if (![TitleTest]::PostMessage($window, 256, 27, 0)) { throw 'Return failed' }
                Start-Sleep -Milliseconds 300
                $lock = [IO.File]::OpenRead($third)
                try {
                    Send-TitleClick $window 736 366
                    Send-TitleClick $window 560 366
                    Start-Sleep -Milliseconds 350
                    if (!(Test-Path -LiteralPath $third)) { throw 'Locked slot disappeared' }
                } finally { $lock.Dispose() }
                Send-TitleClick $window 560 366 # Retry after releasing the lock
                Start-Sleep -Milliseconds 400
                if (Test-Path -LiteralPath $third) { throw 'Confirmed deletion failed' }
                if (!(Test-Path -LiteralPath $first) -or !(Test-Path -LiteralPath $badSlot)) { throw 'Another slot disappeared' }
                Send-TitleClick $window 480 366 # The emptied slot must immediately be reusable
                Start-Sleep -Milliseconds 250
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0 -or !(Test-Path -LiteralPath $third)) {
                    throw 'Could not reuse deleted slot'
                }
                Write-Output 'Modal cancellation, locked delete, retry and reuse passed'
                continue
            }
            # Each slot enters the level. Escape must return to the selector,
            # where the title Exit button must still be inactive.
            $y = 174 + 96 * (($trip - 1) % 3)
            Send-TitleMessage $window 513 480 $y
            Send-TitleMessage $window 514 480 $y
            Start-Sleep -Milliseconds 240
            if ($trip -eq 5) {
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Bad slot exit failed' }
                if (([IO.File]::ReadAllBytes($badSlot) -join ',') -ne '83,81,80,49,128,0,1,2') {
                    throw 'Corrupt save overwritten'
                }
                Write-Output 'Damaged save preserved'
                continue
            }
            if ($trip -eq 4) {
                # Deny replacement once. Escape should leave the level active
                # for a retry and preserve the existing file.
                $lock = [IO.File]::OpenRead($first)
                try {
                    if (![TitleTest]::PostMessage($window, 256, 27, 0)) { throw 'Escape failed' }
                    Start-Sleep -Milliseconds 500
                    if ($game.HasExited -or !(Test-Path -LiteralPath "$first.tmp") -or
                        [IO.File]::GetLastWriteTimeUtc($first).Year -ne 2000) { throw 'Failed save was unsafe' }
                } finally { $lock.Dispose() }
                # A fresh process must restore the seeded coordinate and save
                # it unchanged on WM_CLOSE, including when no input was sent.
                if (![TitleTest]::PostMessage($window, 16, 0, 0)) { throw 'Close failed' }
                if (!$game.WaitForExit(10000) -or $game.ExitCode -ne 0) { throw 'Save on close failed' }
                if (([IO.File]::ReadAllBytes($first) -join ',') -ne '83,81,80,49,128,0,127,255' -or
                    [IO.File]::GetLastWriteTimeUtc($first).Year -eq 2000) { throw 'Restore failed' }
                Write-Output 'Profile restored across launches and saved on close'
                continue
            }
            if (![TitleTest]::PostMessage($window, 256, 68, 0)) { throw 'Right key failed' }
            Start-Sleep -Milliseconds 300
            if (![TitleTest]::PostMessage($window, 256, 32, 0)) { throw 'Attack failed' }
            Start-Sleep -Milliseconds 480
            if (![TitleTest]::PostMessage($window, 256, 87, 0)) { throw 'Jump failed' }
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
            $bytes = [IO.File]::ReadAllBytes((Join-Path $fixture "omega-$trip.sqp"))
            if ($bytes.Length -ne 8 -or ($bytes[0..3] -join ',') -ne '83,81,80,49' -or
                $bytes[4]+$bytes[6] -ne 255 -or $bytes[5]+$bytes[7] -ne 255) { throw "Bad slot $trip" }
            if ($trip -eq 1) {
                [IO.File]::WriteAllBytes($first, [byte[]](83,81,80,49,128,0,127,255))
                [IO.File]::SetLastWriteTimeUtc($first, [datetime]'2000-01-01')
            } elseif ([IO.File]::GetLastWriteTimeUtc($first).Year -ne 2000) { throw 'Inactive slot changed' }
            Write-Output "Menu trip $trip and Exit click passed"
        } finally {
            if (!$game.HasExited) { $game.Kill(); $game.WaitForExit() }
            $game.Dispose()
        }
    }
} finally {
    foreach ($name in 'title.rgba','save-select.rgba','squally.sqa','dummy.sqa','orc.sqa','troll.sqa','guano.sqa','zone-1-0.sqm','zone-1-1.sqm','zone-1-2.sqm','zone-1-3.sqm','mages-guild.sqm','gauntlet-entrance.sqm','gauntlet-1.sqm','gauntlet-2.sqm','gauntlet-3.sqm','gauntlet-4.sqm','mages-prison.sqm','elbridge.sqm','omega-1.sqp','omega-2.sqp','omega-3.sqp') {
        $path = Join-Path $fixture $name
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
        if (Test-Path -LiteralPath "$path.tmp") { Remove-Item -LiteralPath "$path.tmp" }
    }
    Remove-Item -LiteralPath $fixture
}
