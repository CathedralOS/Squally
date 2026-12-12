param([string]$Resources = "$PSScriptRoot/../../Squally/Resources/Private")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$menus = Join-Path $Resources 'UI/Menus'
$dest = Join-Path $PSScriptRoot '../squally/build'
New-Item -ItemType Directory -Force -Path $dest | Out-Null

# Convert PNG to straight RGBA at half of the game's 1920x1080 design size.
# The pack stores individual layers, so the engine owns compositing.
function Write-MenuSprite([string]$PathName, [int]$X, [int]$Y, [string]$Label = '', [string]$Icon = '', [int]$LabelY = -1, [int]$FontSize = 13) {
    $source = [Drawing.Image]::FromFile((Join-Path $menus $PathName))
    $width = [int][Math]::Ceiling($source.Width / 2)
    $height = [int][Math]::Ceiling($source.Height / 2)
    $image = [Drawing.Bitmap]::new($width, $height)
    $graphics = [Drawing.Graphics]::FromImage($image)
    try {
        $graphics.InterpolationMode = 'HighQualityBicubic'
        $graphics.PixelOffsetMode = 'HighQuality'
        $graphics.DrawImage($source, 0, 0, $width, $height)
        if ($Label) {
            $symbol = $null
            $labelX = $width / 2
            if ($LabelY -lt 0) { $LabelY = $height / 2 }
            $font = [Drawing.Font]::new('Segoe UI', $FontSize, [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel)
            $format = [Drawing.StringFormat]::new()
            try {
                if ($Icon) {
                    $symbol = [Drawing.Image]::FromFile((Join-Path $menus "OptionsMenu/Icon$Icon.png"))
                    $graphics.DrawImage($symbol, 15, 11, 19, 17)
                    $labelX += 12
                }
                $graphics.TextRenderingHint = 'AntiAliasGridFit'
                $format.Alignment = 'Center'
                $format.LineAlignment = 'Center'
                $graphics.DrawString($Label, $font, [Drawing.Brushes]::Black, [Drawing.PointF]::new(($labelX+1),($LabelY+1)), $format)
                $graphics.DrawString($Label, $font, [Drawing.Brushes]::White, [Drawing.PointF]::new($labelX,$LabelY), $format)
            } finally { $format.Dispose(); $font.Dispose(); if ($symbol) { $symbol.Dispose() } }
        }
        $graphics.Flush()
        $rectangle = [Drawing.Rectangle]::new(0,0,$width,$height)
        $bits = $image.LockBits($rectangle, 'ReadOnly', 'Format32bppArgb')
        try {
            $bytes = [byte[]]::new(4 * $width * $height)
            [Runtime.InteropServices.Marshal]::Copy($bits.Scan0, $bytes, 0, $bytes.Length)
        } finally { $image.UnlockBits($bits) }
        for ($i=0; $i -lt $bytes.Length; $i+=4) {
            $blue = $bytes[$i]
            $bytes[$i] = $bytes[$i+2]
            $bytes[$i+2] = $blue
        }
        foreach ($field in $width,$height,$X,$Y) { $writer.Write([uint16]$field) }
        $writer.Write($bytes)
    } finally { $graphics.Dispose(); $image.Dispose(); $source.Dispose() }
}

$stream = [IO.MemoryStream]::new()
$writer = [IO.BinaryWriter]::new($stream)
try {
    $writer.Write([Text.Encoding]::ASCII.GetBytes('SQT1'))
    Write-MenuSprite Backgrounds/ForestBackground.png 960 540
    Write-MenuSprite Backgrounds/LightTrees.png 960 540
    Write-MenuSprite Backgrounds/FarVines.png 960 760
    Write-MenuSprite Backgrounds/MidgroundTrees.png 960 540
    Write-MenuSprite Backgrounds/Fog.png 960 420
    Write-MenuSprite Backgrounds/Tree.png 998 720
    Write-MenuSprite Backgrounds/Vines.png 960 884
    Write-MenuSprite Backgrounds/Fog.png 960 284
    Write-MenuSprite Backgrounds/BottomSoil.png 960 0
    Write-MenuSprite Backgrounds/TopLeaves.png 960 1048
    Write-MenuSprite Backgrounds/Light.png 960 900
    Write-MenuSprite Backgrounds/Ether.png 960 838
    Write-MenuSprite TitleScreen/TitleBar.png 320 540
    Write-MenuSprite TitleScreen/Title.png 320 1028
    foreach ($button in @(
        @('Story Mode','Story',828), @('Hacking Tutorials','Lightbulb',684),
        @('Options','Cogs',396), @('Exit','Exit',252), @('Debug Menu','Tools',108)
    )) {
        Write-MenuSprite TitleScreen/TitleButton.png 320 $button[2] $button[0] $button[1]
        Write-MenuSprite TitleScreen/TitleButtonHover.png 320 $button[2] $button[0] $button[1]
    }
    [IO.File]::WriteAllBytes((Join-Path $dest 'title.rgba'), $stream.ToArray())
} finally { $writer.Dispose(); $stream.Dispose() }

# The save selector uses the generic forest background and its own controls.
$stream = [IO.MemoryStream]::new()
$writer = [IO.BinaryWriter]::new($stream)
try {
    $writer.Write([Text.Encoding]::ASCII.GetBytes('SQS3'))
    Write-MenuSprite Backgrounds/DarkBackground.png 960 540
    Write-MenuSprite Backgrounds/LightTrees.png 960 220
    Write-MenuSprite Backgrounds/MidgroundTrees2.png 960 540
    Write-MenuSprite Backgrounds/Webs.png 960 508
    Write-MenuSprite Backgrounds/Fog.png 960 420
    Write-MenuSprite Backgrounds/Vines.png 960 884
    Write-MenuSprite Backgrounds/Fog.png 960 284
    Write-MenuSprite Backgrounds/BottomSoil.png 960 72
    Write-MenuSprite Backgrounds/TopLeaves.png 960 1048
    Write-MenuSprite Backgrounds/Light.png 960 824
    Write-MenuSprite Generic/LargeMenu.png 960 540 'Select a Save' -LabelY 65 -FontSize 21
    foreach ($y in 732,540,348) {
        Write-MenuSprite SaveSelectMenu/Row.png 960 $y 'New Game' -FontSize 16
        Write-MenuSprite SaveSelectMenu/RowSelected.png 960 $y 'New Game' -FontSize 16
    }
    Write-MenuSprite Buttons/WoodButton.png 960 120 'Return'
    Write-MenuSprite Buttons/WoodButtonSelected.png 960 120 'Return'
    Write-MenuSprite PauseMenu/CloseButton.png 1540 908
    Write-MenuSprite PauseMenu/CloseButtonSelected.png 1540 908
    Write-MenuSprite SaveSelectMenu/Row.png 960 540 'Continue - Endian Forest' -FontSize 16
    Write-MenuSprite SaveSelectMenu/RowSelected.png 960 540 'Continue - Endian Forest' -FontSize 16
    Write-MenuSprite SaveSelectMenu/Row.png 960 540 'Save unavailable' -FontSize 16
    foreach ($y in 732,540,348) {
        Write-MenuSprite Buttons/TrashV2Button.png 1472 $y
        Write-MenuSprite Buttons/TrashV2ButtonHover.png 1472 $y
    }
    # One black texel scaled to cover the window behind the modal.
    foreach ($field in 1,1,960,540) { $writer.Write([uint16]$field) }
    $writer.Write([byte[]](0,0,0,196))
    Write-MenuSprite ConfirmMenu/ConfirmMenu.png 960 540 'Delete save 1?' -LabelY 158 -FontSize 19
    Write-MenuSprite Buttons/WoodButton.png 800 348 'Cancel'
    Write-MenuSprite Buttons/WoodButtonSelected.png 800 348 'Cancel'
    Write-MenuSprite Buttons/WoodButton.png 1120 348 'Accept'
    Write-MenuSprite Buttons/WoodButtonSelected.png 1120 348 'Accept'
    Write-MenuSprite ConfirmMenu/ConfirmMenu.png 960 540 'Delete save 2?' -LabelY 158 -FontSize 19
    Write-MenuSprite ConfirmMenu/ConfirmMenu.png 960 540 'Delete save 3?' -LabelY 158 -FontSize 19
    Write-MenuSprite ConfirmMenu/ConfirmMenu.png 960 540 'Delete failed. Retry?' -LabelY 158 -FontSize 19
    [IO.File]::WriteAllBytes((Join-Path $dest 'save-select.rgba'), $stream.ToArray())
} finally { $writer.Dispose(); $stream.Dispose() }
