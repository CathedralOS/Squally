# Hexus sprites are packed once into the challenge room. Card faces come
# from the source deck and are shared by all matching card handles.
. "$PSScriptRoot/Sarude.ps1"
function Write-Hexus($Mage) {
    $duel = $Mage -eq 'Sarude'
    $kind = if ($duel) { 43 } else { 37 }
    $second = $Mage -eq 'Aster'
    $third = $Mage -eq 'Necron'
    $fourth = $Mage -eq 'Igneus'
    $roomNumber = if ($fourth) { '04' } elseif ($third) { '03' } elseif ($second) { '02' } else { '01' }
    $deck = "$Resources/Private/Hexus"
    $tutorial = "$Resources/../Data/Strings/Hexus/Tutorials/A"
    $gold = '#ffdb80'
    $paper = '#fff6db'
    $blue = '#7ddcff'
    $green = '#98ee9e'
    $colors = $blue,$paper,$green
    $names = 'BINARY','DECIMAL','HEX'
    $format = [Drawing.StringFormat]::new()
    $format.Alignment = 'Center'
    $format.LineAlignment = 'Center'
    function Draw-Picture($File,$X,$Y,$W,$H) {
        $item = [Drawing.Image]::FromFile($File)
        try { $g.DrawImage($item,[int]$X,[int]$Y,[int]$W,[int]$H) } finally { $item.Dispose() }
    }
    function Draw-TextBox($Text,$X,$Y,$W,$H,$Size,$Color,$Style = 'Bold') {
        $font = [Drawing.Font]::new('Segoe UI',$Size,[Drawing.FontStyle]$Style,[Drawing.GraphicsUnit]::Pixel)
        $brush = [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml($Color))
        try {
            $box = [Drawing.RectangleF]::new($X,$Y,$W,$H)
            $g.DrawString([string]$Text,$font,$brush,$box,$format)
        } finally { $brush.Dispose(); $font.Dispose() }
    }
    function Draw-Box($X,$Y,$W,$H,$Color,$Alpha = 255) {
        $brush = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb($Alpha,[Drawing.ColorTranslator]::FromHtml($Color)))
        try { $g.FillRectangle($brush,$X,$Y,$W,$H) } finally { $brush.Dispose() }
    }
    function Draw-Rim($X,$Y,$W,$H,$Color,$Thickness = 2) {
        $pen = [Drawing.Pen]::new([Drawing.ColorTranslator]::FromHtml($Color),$Thickness)
        try { $g.DrawRectangle($pen,$X,$Y,$W,$H) } finally { $pen.Dispose() }
    }
    function Write-Piece($W,$H,[scriptblock]$Paint) {
        $image = [Drawing.Bitmap]::new($W,$H)
        $g = [Drawing.Graphics]::FromImage($image)
        try {
            $g.SmoothingMode = 'AntiAlias'
            $g.InterpolationMode = 'HighQualityBicubic'
            $g.TextRenderingHint = 'AntiAliasGridFit'
            & $Paint
            $g.Flush()
            Write-Layer $image $kind 0 0 0
        } finally { $g.Dispose(); $image.Dispose() }
    }
    try {
        # 0 board, 1 interaction prompt
        Write-Piece 960 540 {
            Draw-Picture "$deck/Gameboard.png" 0 0 960 540
            Draw-Box 0 0 960 540 '#140f18' 62
            Draw-Box 12 12 218 516 '#140f1b' 207
            Draw-Rim 12 12 218 516 '#866741'
            Draw-TextBox 'H E X U S' 18 19 206 37 26 $gold
            $caption = if ($duel) { 'MAGES GUILD' } else { "GAUNTLET   /   $roomNumber" }
            Draw-TextBox $caption 18 54 206 22 12 $paper
            foreach ($side in 0,1) {
                $y = 90+193*$side
                $label = $Mage,'Squally'
                $face = "Npcs/Mages/$Mage",'Squally'
                Draw-Box 26 $y 190 168 '#302433' 202
                Draw-Rim 26 $y 190 168 '#735842' 1
                Draw-Picture "$art/Entities/$($face[$side])/Emblem.png" 37 ($y+13) 62 62
                Draw-TextBox $label[$side] 101 ($y+13) 108 30 20 $paper
                if ($side -eq 0 -and !$second -and !$duel) { Draw-TextBox 'PASSED' 101 ($y+43) 108 22 12 $blue }
                Draw-TextBox 'TOTAL' 35 ($y+91) 80 28 14 $gold
                Draw-TextBox 'LIVES' 35 ($y+132) 80 24 12 $paper
            }
            Draw-TextBox 'Esc   Leave match' 18 474 206 38 14 '#cfc4af'
            foreach ($row in 0..5) {
                $suit = $row%3
                $y = $row*69+4
                $color = $colors[$suit]
                Draw-Box 246 $y 468 66 '#110f18' 147
                Draw-Box 246 $y 4 66 $color
                Draw-TextBox $names[$suit] 253 $y 78 66 13 $color
                $suffix = 'Bin','Dec','Hex'
                Draw-Picture "$deck/RowTotalSocket$($suffix[$suit]).png" 652 ($y+6) 54 54
            }
            Draw-Box 246 209 468 3 $gold
            Draw-Box 246 422 468 118 '#19131d' 209
            if ($duel) { return }
            Draw-TextBox 'HAND' 251 448 73 36 15 $gold
            $keys = if ($third) { 'KEY 1' } elseif ($second -or $fourth) { 'KEY 2' } else { '1   2   3' }
            Draw-TextBox $keys 251 479 73 26 13 $paper
        }
        Write-Hint 0 0 "V   Challenge $Mage" $kind
        if ($duel) { Write-SarudePieces; return }
        # 2..9 field faces, 10..12 hand faces
        $suits = 0,0,0,1,1,2,2,2,0,1,2
        $values = 0,8,12,7,11,1,3,13,12,11,13
        if ($second) {
            $suits = 0,0,1,1,1,2,2,2,0,1,2
            $values = 0,8,15,7,9,4,7,12,12,15,13
        }
        if ($third) {
            # Decimal 8 occupies the unused middle hand slot as a field face.
            $suits = 0,0,0,1,1,1,2,2,0,1,2
            $values = 0,12,14,6,13,5,7,13,14,8,13
        }
        if ($fourth) {
            $suits = 1,1,1,1
            $values = 0,2,1,15
        }
        foreach ($index in 0..10) {
            if ($fourth -and $index -eq 9) {
                Write-Piece 68 100 {
                    Draw-Picture "$deck/Special/Mov.png" 0 0 68 100
                    Draw-Box 0 74 68 26 '#120f1b' 239
                    Draw-TextBox 'MOV' 0 73 68 26 17 $gold
                    Draw-Rim 1 1 66 98 $gold 2
                }
                continue
            }
            if ($fourth -and $index -gt 3) { Write-Piece 1 1 {}; continue }
            $suit = $suits[$index]
            $value = $values[$index]
            $type = @('Binary','Decimal','Hex')[$suit]
            $base = @(2,10,16)[$suit]
            $text = [Convert]::ToString($value,$base).ToUpperInvariant()
            if ($base -eq 2) { $text = $text.PadLeft(4,'0') }
            $big = $index -ge 8 -and !($third -and $index -eq 9)
            $w = if ($big) { 68 } else { 42 }
            $h = if ($big) { 100 } else { 60 }
            Write-Piece $w $h {
                Draw-Picture "$deck/$type/$value.png" 0 0 $w $h
                $bar = if ($big) { 26 } else { 18 }
                $font = if ($big) { 17 } else { 12 }
                Draw-Box 0 ($h-$bar) $w $bar '#120f1b' 239
                Draw-TextBox $text 0 ($h-$bar-1) $w $bar $font $colors[$suit]
                Draw-Rim 1 1 ($w-2) ($h-2) $colors[$suit] 2
            }
        }
        Write-Piece 78 110 { Draw-Rim 2 2 74 106 $gold 3 }
        Write-Piece 468 66 { Draw-Box 0 0 468 66 $gold 27; Draw-Rim 2 2 464 62 $gold 3 }
        # 15..24 score digits, 25..34 row digits
        foreach ($digit in 0..9) { Write-Piece 24 46 { Draw-TextBox $digit -4 0 32 46 36 $paper } }
        foreach ($digit in 0..9) { Write-Piece 14 30 { Draw-TextBox $digit -3 0 20 30 21 $paper } }
        # 35..41 guided steps, 42..48 play and result states
        $keys = 'ScoreTotals','LossDisplay','RowTotals','BinCards','DecCards','HexCards','HandCards','Play','Bin','Dec','Hex','WinningRound','Victory','Defeat'
        $labels = 'Total score','Lives','Row scores','Binary','Decimal','Hexadecimal','Your hand','Play a card','Binary  1100','Decimal  11','Hex  D','Claim victory','Victory','Defeat'
        if ($second) {
            $labels[0] = 'Your lead'
            $labels[1] = 'Save cards'
            $labels[2] = 'Last stand'
            $labels[7] = 'Defend'
            $labels[9] = 'Decimal  15'
        }
        if ($third) {
            $labels[0] = 'Behind on points'
            $labels[1] = 'Your hand'
            $labels[2] = 'Surrender'
            $labels[7] = 'Save your card'
            $labels[8] = 'Binary  1110'
        }
        function Write-Panel {
            Write-Piece 218 516 {
                Draw-Box 0 0 218 516 '#15111e' 236
                Draw-Rim 1 1 215 513 '#93724d'
                Draw-TextBox $tag 6 18 206 26 13 $gold
                Draw-TextBox $heading 6 49 206 38 22 $paper
                Draw-Box 50 98 118 1 '#95724b'
                Draw-TextBox $line 14 110 190 217 16 $paper 'Regular'
                Draw-TextBox $tip 6 352 206 36 14 '#d3c6ba'
                Draw-Box 14 403 190 54 '#694523'
                Draw-Rim 14 403 190 54 $gold
                Draw-TextBox $button 14 403 190 54 16 $paper
                Draw-TextBox "$($Mage.ToUpperInvariant())    /    ENDIAN FOREST" 6 471 206 31 11 '#bba486'
            }
        }
        foreach ($n in 0..13) {
            # Reserve the shared page indices without rasterizing unreachable panels.
            if (($fourth -and $n -in 1,2,3,4,5,6) -or ($second -and $n -in 3,4,5,6,8,10,13) -or ($third -and $n -in 3,4,5,6,9,10)) {
                Write-Piece 1 1 {}
                continue
            }
            $key = $keys[$n]
            $line = switch ($n) {
                7 { 'Choose a card in your hand, then play it on the matching row.' }
                8 { '1100 in binary is 12. Play this card on your blue row.' }
                9 { 'This card adds 11 to the white row. Its 7 stays in play.' }
                10 { 'D in hexadecimal is 13. Play this card on your green row.' }
                13 { 'Alder had the higher score when you passed. You lost your last life.' }
                default { (Get-Content "$tutorial/$key.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en }
            }
            $button = switch ($n) {
                7 { 'P    Pass' }
                11 { 'P    Claim victory' }
                12 { 'Enter    Continue' }
                13 { 'Enter    Retry' }
                default { if ($n -lt 7) { 'Enter    Next' } else { 'Enter    Play card' } }
            }
            $tag = if ($n -lt 7) { "LESSON    $($n+1) / 7" } elseif ($n -ge 12) { 'MATCH OVER' } else { 'FINAL ROUND' }
            $tip = if ($n -lt 7) { 'S    Skip tutorial' } elseif ($n -in 8,9,10) { 'Esc    Deselect' } elseif ($n -eq 7) { '1 / 2 / 3    Select' } elseif ($n -eq 11) { 'Alder has passed.' } else { 'Esc    Return' }
            $heading = $labels[$n]
            if ($second) {
                if ($n -lt 3) {
                    $tag = "LESSON    $($n+1) / 3"
                    $step = @('ScoreLead','SaveCards','UseLastStand')[$n]
                    $line = (Get-Content "$tutorial/../B/$step.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en
                }
                if ($n -eq 7) {
                    $tag = 'ROUND   2'
                    $line = 'End your turn and let Aster play the last card in hand. Any card you keep stays in your hand for the final round.'
                    $button = 'P    Last stand'
                    $tip = '2    Select card'
                }
                if ($n -eq 9) { $tag = 'PLAY CARD'; $line = 'Add 15 to your decimal row. Once played, this card is gone for the rest of the match.' }
                if ($n -eq 11) { $tip = 'Aster has passed.' }
            }
            if ($third) {
                if ($n -lt 3) {
                    $tag = "LESSON    $($n+1) / 3"
                    $step = @('OpponentLead','NotEnoughToWin','UseSurrender')[$n]
                    $line = (Get-Content "$tutorial/../C/$step.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en
                }
                if ($n -eq 7) {
                    $tag = 'ROUND   2'
                    $line = 'Necron has passed at 38. Even with 14 more points you would only reach 32. Give up one life to keep your card.'
                    $button = 'P    Surrender'
                    $tip = '1    Select card'
                }
                if ($n -eq 8) { $tag = 'PLAY CARD'; $line = '1110 in binary is 14. Play it on the blue row to add 14 points.' }
                if ($n -eq 11) { $tip = 'Necron has passed.' }
                if ($n -eq 13) { $line = 'Necron won the last round with Decimal 8. Try surrendering the earlier round and saving Binary 14.' }
            }
            if ($fourth) {
                if ($n -eq 0) {
                    $tag = 'LESSON    1 / 1'
                    $heading = 'Copy a value'
                    $line = (Get-Content "$tutorial/../D/UseMov.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en
                }
                if ($n -eq 7) {
                    $heading = 'Play MOV'
                    $line = 'Igneus has passed. You have one card left. Copy a low value onto a high card to turn the round around.'
                    $button = '2    Select MOV'
                    $tip = 'P    Surrender'
                }
                if ($n -eq 8) {
                    $heading = 'Out of cards'
                    $line = 'The copy is complete, but Igneus still leads. Pass to finish the match.'
                    $button = 'P    Pass'
                    $tip = 'Igneus has passed.'
                }
                if ($n -eq 9) {
                    $tag = 'MOV    1 / 2'
                    $heading = 'Pick a source'
                    $line = 'Click one of your two cards or press its gold number. MOV copies the value and leaves the original card in place.'
                    $tip = '1 or 2    Choose'
                    $button = 'Esc    Cancel'
                }
                if ($n -eq 10) {
                    $tag = 'MOV    2 / 2'
                    $heading = 'Pick a target'
                    $line = 'The blue border marks your source. Click a different card or press its gold number to replace its value.'
                    $tip = '1 to 4    Choose'
                    $button = 'Esc    Back'
                }
                if ($n -eq 11) { $tip = 'Igneus has passed.' }
                if ($n -eq 13) { $line = 'Igneus won the final round. Try copying your zero onto the most valuable opposing card.' }
            }
            Write-Panel
        }
        # 49..51 focus borders, 52..53 life counters.
        Write-Piece 194 48 { Draw-Rim 2 2 190 44 $gold 2 }
        Write-Piece 194 32 { Draw-Rim 2 2 190 28 $gold 2 }
        Write-Piece 464 114 { Draw-Rim 2 2 460 110 $gold 2 }
        foreach ($alive in 0,1) {
            Write-Piece 70 24 {
                Draw-TextBox "$alive  /  2" 0 0 70 24 16 $paper
            }
        }
        foreach ($label in 'YOUR TURN','VICTORY','DEFEAT') {
            Write-Piece 108 22 { Draw-TextBox $label 0 0 108 22 12 $green }
        }
        if ($fourth) {
            # 57..60 field shortcuts, 61 selected source, 62..63 copied values.
            foreach ($shortcut in 1..4) {
                Write-Piece 28 28 {
                    Draw-Box 0 0 28 28 '#251a14'
                    Draw-Rim 1 1 26 26 $gold
                    Draw-TextBox $shortcut 0 0 28 28 16 $gold
                }
            }
            Write-Piece 46 64 { Draw-Rim 2 2 42 60 $blue 3 }
            foreach ($copied in 0,2) {
                Write-Piece 42 20 {
                    Draw-Box 0 0 42 20 '#143449'
                    Draw-TextBox $copied 0 0 42 20 13 $blue
                    Draw-Rim 1 1 40 18 $blue 1
                }
            }
        }
        if ($third) {
            Write-Piece 70 24 { Draw-TextBox '2  /  2' 0 0 70 24 16 $paper }
            Write-Piece 108 22 { Draw-TextBox 'ROUND LOST' 0 0 108 22 12 $gold }
            Write-Piece 1 1 {}
            $tag = 'ROUND   2'
            $heading = 'Round lost'
            $line = 'You lost one life. Both players now have one life left. Only Binary 0 and cards still in hand carry over.'
            $tip = 'Necron plays first'
            $button = 'Enter    Next round'
            Write-Panel
            $tag = 'FINAL ROUND'
            $heading = 'Your move'
            $line = 'Necron played Decimal 8 and passed. Play the 14 you saved to take the lead.'
            $tip = 'P    Surrender'
            $button = '1    Select card'
            Write-Panel
            $heading = 'Empty hand'
            $line = 'Necron played Decimal 8. You have no cards left to answer it.'
            $tip = 'Necron has passed.'
            $button = 'P    Surrender'
            Write-Panel
            Write-Piece 1 1 {}
        }
        if ($second) {
            Write-Piece 70 24 { Draw-TextBox '2  /  2' 0 0 70 24 16 $paper }
            foreach ($label in 'ROUND WON','DRAW') { Write-Piece 108 22 { Draw-TextBox $label 0 0 108 22 12 $gold } }
            $tag = 'ROUND   2'
            $heading = 'Round won'
            $line = 'Aster played Hex 7, but your lead held. Each of you has one life left. Only Binary 0 stays on the field.'
            $tip = 'Keep unplayed cards'
            $button = 'Enter    Next round'
            Write-Panel
            $tag = 'FINAL ROUND'
            $heading = 'Your move'
            $line = 'Aster has no cards left. Play the 15 you saved to take the lead.'
            $tip = 'P    Pass for a draw'
            $button = '2    Select card'
            Write-Panel
            $heading = 'Empty hands'
            $line = 'Neither player has a card left. Passing on a tie costs both players a life.'
            $tip = 'Aster has passed.'
            $button = 'P    Pass'
            Write-Panel
            $tag = 'MATCH OVER'
            $heading = 'Draw'
            $line = 'You both lost your last life. Keep Decimal 15 until the final round to break the tie.'
            $tip = 'Esc    Return'
            $button = 'Enter    Retry'
            Write-Panel
        }
    } finally { $format.Dispose() }
}
