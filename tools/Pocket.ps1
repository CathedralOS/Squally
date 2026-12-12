function Write-Pocket {
    $folder = 'Entities/EndianForest/Lycan'
    $foot = 'Space or Enter to continue'
    Write-Dialogue 'Squally' (Read-GuildString "$folder/LetMeIntoTown") 'Squally' $foot 56
    Write-Dialogue 'Lycan' (Read-GuildString "$folder/NobodyAllowedIntoTown") 'Npcs/EndianForest/Lycan' $foot 56
    Write-Hint 0 0 'V   Talk to Lycan' 56
    Write-Hint 0 0 'Shift + click Lycan' 56
    Write-Hint 0 0 'Guano is sneaking...' 56

    $icon = [Drawing.Bitmap]::new("$art/Items/Keys/KEY 6.png")
    $font = [Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    try {
        # Keep independent rolls as small text sprites over one key panel.
        foreach ($label in 'Town Key','Clover','Feather','Honey','Acorn','Bamboo','Gunpowder T1','Wood','Coal','Copper','Quartz') {
            $panel = $label -eq 'Town Key'
            $image = if ($panel) { [Drawing.Bitmap]::new(340,84) } else { [Drawing.Bitmap]::new(140,28) }
            $g = [Drawing.Graphics]::FromImage($image)
            try {
                $g.TextRenderingHint = 'AntiAliasGridFit'
                if ($panel) {
                    $g.Clear([Drawing.Color]::FromArgb(234,24,19,40))
                    $g.FillRectangle([Drawing.Brushes]::Goldenrod,0,0,3,84)
                    $g.DrawImage($icon,11,13,56,56)
                    $g.DrawString($label,$font,[Drawing.Brushes]::Gold,76,12)
                } else {
                    $g.DrawString($label,$font,[Drawing.Brushes]::White,0,0)
                }
                $g.Flush()
                Write-Layer $image 56 0 0 0
            } finally { $g.Dispose(); $image.Dispose() }
        }
    } finally { $font.Dispose(); $icon.Dispose() }
}
