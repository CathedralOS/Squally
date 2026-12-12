# Guano's prison gate uses four runes. Keep numbers and markers separate
# so the preview can evaluate every editable multiplier at runtime.
function Write-GuanoGate($Object, $X, $Y) {
    $trigger = $map.objectgroup.object | Where-Object { $_.name -eq 'trigger' -and $_.properties.property.value -contains 'explain-door' }
    $helper = $map.objectgroup.object | Where-Object name -eq 'guano'
    if (!$trigger -or !$helper -or $Object.properties.property.value -notcontains 'mul-door-unlocked') { throw 'Missing Guano rescue route' }
    foreach ($field in 52,$trigger.x,([double]$trigger.x+[double]$trigger.width),$X,$Y,([double]$helper.x+[double]$helper.width/2),$floor[0].Y) {
        $writer.Write([uint16][double]$field)
    }
    $base = 'Objects/Doors/PuzzleDoor'
    Write-Decor "$base/Gate/Gate" 53 $X ($Y-128) 0
    Write-Decor "$base/Gate/Front" 2 $X ($Y-24) 0
    # 0..8 dialogue and party notification. The final hint describes
    # following, until the separate pickpocket interaction is available.
    $folder = 'Quests/EndianForest/RescueGuano'
    $name = Read-GuildString 'Entities/Names/Helpers/EndianForest/Guano'
    $portrait = 'Helpers/EndianForest/Guano'
    $next = 'Space or Enter to continue'
    Write-Dialogue $name (Read-GuildString "$folder/A_GetMeOutOfHere") $portrait $next 54
    Write-Dialogue 'Squally' (Read-GuildString 'Ellipses') 'Squally' $next 54
    Write-Dialogue $name (Read-GuildString "$folder/B_WhatGotMeInHere") $portrait $next 54
    Write-Dialogue 'Scrappy' (Read-GuildString "$folder/C_WeShouldHelpHim") 'Helpers/EndianForest/Scrappy' $next 54
    foreach ($line in 'D_DoorTech','E_Freedom','F_NotMuchOfAFighter','G_HelpYouFindThings') {
        Write-Dialogue $name (Read-GuildString "$folder/$line") $portrait $next 54
    }
    Write-Dialogue 'Party' (Read-GuildString 'Notifications/Party/HelperJoinedParty').Replace('%s1',$name) $portrait $next 54
    Write-Objective (Read-GuildString 'Objectives/EndianForest/EF_RescueGuano').Replace('%s1',$name) 54
    Write-Objective (Read-GuildString 'Objectives/EndianForest/EF_SneakIntoTown') 54
    Write-Hint 0 0 'Tab   Edit gate' 54
    foreach ($file in 'Rune','RuneGreen','RuneRed','Marker') { Write-Decor "$base/$file" 54 0 0 0 }
    # 16..43 numeric labels for 0..3 multiplied by 0..9.
    $font = [Drawing.Font]::new('Consolas',20,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    $small = [Drawing.Font]::new('Segoe UI',15,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    $format = [Drawing.StringFormat]::new()
    $format.Alignment = 'Center'
    $format.LineAlignment = 'Center'
    try {
        foreach ($digit in 0..27) {
            $image = [Drawing.Bitmap]::new(40,28)
            $g = [Drawing.Graphics]::FromImage($image)
            try {
                $g.TextRenderingHint = 'AntiAliasGridFit'
                $g.DrawString([string]$digit,$font,[Drawing.Brushes]::White,20,14,$format)
                $g.Flush()
                Write-Layer $image 54 0 0 0
            } finally { $g.Dispose(); $image.Dispose() }
        }
        $image = [Drawing.Bitmap]::new(544,300)
        $g = [Drawing.Graphics]::FromImage($image)
        try {
            $g.TextRenderingHint = 'AntiAliasGridFit'
            $g.Clear([Drawing.Color]::FromArgb(250,21,16,33))
            $g.FillRectangle([Drawing.Brushes]::MediumPurple,0,0,544,3)
            $g.DrawString('HACKER MODE     /     PRISON GATE',$small,[Drawing.Brushes]::Gold,22,16)
            $g.DrawString('Match all four products to lift the gate.',$small,[Drawing.Brushes]::White,22,44)
            $g.FillRectangle([Drawing.Brushes]::Black,24,76,496,40)
            $g.DrawString('> imul zcx,',$font,[Drawing.Brushes]::SpringGreen,36,85)
            $g.FillRectangle([Drawing.Brushes]::DarkSlateBlue,170,82,40,28)
            foreach ($i in 0..2) {
                $g.DrawString(@('Input','Product','Target')[$i],$small,[Drawing.Brushes]::LightSteelBlue,24,(135+34*$i))
            }
            $g.DrawString('0–9   Multiplier          Enter   Run          Esc   Cancel',$small,[Drawing.Brushes]::Gold,22,258)
            $g.Flush()
            Write-Layer $image 54 0 0 0
        } finally { $g.Dispose(); $image.Dispose() }
    } finally { $format.Dispose(); $font.Dispose(); $small.Dispose() }
}
