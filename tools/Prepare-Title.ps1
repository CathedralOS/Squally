param([string]$Resources = "$PSScriptRoot/../../Squally/Resources/Private")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$menus = Join-Path $Resources 'UI/Menus'
$dest = Join-Path $PSScriptRoot '../squally/build'
New-Item -ItemType Directory -Force -Path $dest | Out-Null

# Convert PNG to straight RGBA at half of the game's 1920x1080 design size.
# The pack stores individual layers, so the engine owns compositing.
function Write-TitleSprite([string]$PathName, [int]$X, [int]$Y, [string]$Label = '', [string]$Icon = '') {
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
            $symbol = [Drawing.Image]::FromFile((Join-Path $menus "OptionsMenu/Icon$Icon.png"))
            $font = [Drawing.Font]::new('Segoe UI', 13, [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel)
            $format = [Drawing.StringFormat]::new()
            try {
                $graphics.DrawImage($symbol, 15, 11, 19, 17)
                $graphics.TextRenderingHint = 'AntiAliasGridFit'
                $format.Alignment = 'Center'
                $format.LineAlignment = 'Center'
                $graphics.DrawString($Label, $font, [Drawing.Brushes]::Black, [Drawing.PointF]::new(93,21), $format)
                $graphics.DrawString($Label, $font, [Drawing.Brushes]::White, [Drawing.PointF]::new(92,20), $format)
            } finally { $format.Dispose(); $font.Dispose(); $symbol.Dispose() }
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
    Write-TitleSprite Backgrounds/ForestBackground.png 960 540
    Write-TitleSprite Backgrounds/LightTrees.png 960 540
    Write-TitleSprite Backgrounds/FarVines.png 960 760
    Write-TitleSprite Backgrounds/MidgroundTrees.png 960 540
    Write-TitleSprite Backgrounds/Fog.png 960 420
    Write-TitleSprite Backgrounds/Tree.png 998 720
    Write-TitleSprite Backgrounds/Vines.png 960 884
    Write-TitleSprite Backgrounds/Fog.png 960 284
    Write-TitleSprite Backgrounds/BottomSoil.png 960 0
    Write-TitleSprite Backgrounds/TopLeaves.png 960 1048
    Write-TitleSprite Backgrounds/Light.png 960 900
    Write-TitleSprite Backgrounds/Ether.png 960 838
    Write-TitleSprite TitleScreen/TitleBar.png 320 540
    Write-TitleSprite TitleScreen/Title.png 320 1028
    foreach ($button in @(
        @('Story Mode','Story',828), @('Hacking Tutorials','Lightbulb',684),
        @('Options','Cogs',396), @('Exit','Exit',252), @('Debug Menu','Tools',108)
    )) {
        Write-TitleSprite TitleScreen/TitleButton.png 320 $button[2] $button[0] $button[1]
        Write-TitleSprite TitleScreen/TitleButtonHover.png 320 $button[2] $button[0] $button[1]
    }
    [IO.File]::WriteAllBytes((Join-Path $dest 'title.rgba'), $stream.ToArray())
} finally { $writer.Dispose(); $stream.Dispose() }
