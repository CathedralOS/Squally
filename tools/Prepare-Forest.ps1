param([string]$Resources = "$PSScriptRoot/../../Squally/Resources")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$art = (Resolve-Path "$Resources/Private/Platformer").Path
[xml]$tmx = Get-Content "$Resources/Public/Platformer/Maps/EndianForest/Zone_1_0.tmx" -Raw
$map = $tmx.map
$width = [int]$map.width * [int]$map.tilewidth
$height = [int]$map.height * [int]$map.tileheight
$dest = Join-Path $PSScriptRoot '../squally/build'
New-Item -ItemType Directory -Force -Path $dest | Out-Null

# SQM1 records have a kind, pixel size, Q10 scale and logical world center in Y-up
# coordinates. Signed fields are biased by 32768. Pixel data is straight RGBA.
function Write-Layer([Drawing.Bitmap]$Image, $Kind, $X, $Y, $Z, $Scale = 1) {
    foreach ($field in $Kind,$Image.Width,$Image.Height,($Scale*1024),($X+32768),($Y+32768),($Z+32768)) {
        $writer.Write([uint16]$field)
    }
    $rect = [Drawing.Rectangle]::new(0,0,$Image.Width,$Image.Height)
    $bits = $Image.LockBits($rect, 'ReadOnly', 'Format32bppArgb')
    try {
        $bytes = [byte[]]::new(4 * $Image.Width * $Image.Height)
        [Runtime.InteropServices.Marshal]::Copy($bits.Scan0,$bytes,0,$bytes.Length)
    } finally { $Image.UnlockBits($bits) }
    for ($i=0; $i -lt $bytes.Length; $i+=4) {
        $blue = $bytes[$i]
        $bytes[$i] = $bytes[$i+2]
        $bytes[$i+2] = $blue
    }
    $writer.Write($bytes)
}

function Write-Decor($PathName, $Kind, $X, $Y, $Z, $Rotation = 0, $MapWidth = 0, $MapHeight = 0) {
    $source = [Drawing.Image]::FromFile("$art/$PathName.png")
    $w = [int][Math]::Ceiling($source.Width / 2)
    $h = [int][Math]::Ceiling($source.Height / 2)
    $image = [Drawing.Bitmap]::new($w,$h)
    $g = [Drawing.Graphics]::FromImage($image)
    try {
        $g.InterpolationMode = 'HighQualityBicubic'
        $g.PixelOffsetMode = 'HighQuality'
        if ($Rotation) { $g.RotateTransform($Rotation) }
        # Mirror edge samples during reduction to avoid transparent seams.
        $attributes = [Drawing.Imaging.ImageAttributes]::new()
        try {
            $attributes.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)
            $rect = [Drawing.Rectangle]::new(0,0,$w,$h)
            $g.DrawImage($source,$rect,0,0,$source.Width,$source.Height,[Drawing.GraphicsUnit]::Pixel,$attributes)
        } finally { $attributes.Dispose() }
        $g.Flush()
        # Repeated axes retain the texture period. The larger of the
        # two axis ratios controls both dimensions in the Rust loader.
        $scale = 1
        if ($MapHeight -gt 0) {
            $sx = if ($Kind -eq 4) { 1 } else { $MapWidth / $source.Width }
            $scale = [Math]::Max([double]$sx, [double]($MapHeight / $source.Height))
        }
        Write-Layer $image $Kind $X $Y $Z $scale
    } finally { $g.Dispose(); $image.Dispose(); $source.Dispose() }
}

# Spriter composes each child's translation in the parent's rotated,
# scaled basis while rotation and scale accumulate independently.
function Get-Transform($Key, $Parent) {
    $r = $Parent.Angle * [Math]::PI / 180
    $x = [double]$Key.x * $Parent.SX
    $y = [double]$Key.y * $Parent.SY
    $sx = if ($Key.HasAttribute('scale_x')) { [double]$Key.scale_x } else { 1 }
    $sy = if ($Key.HasAttribute('scale_y')) { [double]$Key.scale_y } else { 1 }
    @{
        X = $Parent.X + $x * [Math]::Cos($r) - $y * [Math]::Sin($r)
        Y = $Parent.Y + $x * [Math]::Sin($r) + $y * [Math]::Cos($r)
        Angle = $Parent.Angle + [double]$Key.angle
        SX = $Parent.SX * $sx
        SY = $Parent.SY * $sy
    }
}

function Write-Player($X, $Y) {
    $dir = "$art/Entities/Squally"
    [xml]$rig = Get-Content "$dir/Animations.scml" -Raw
    $idle = $rig.spriter_data.entity.animation | Where-Object name -eq Idle
    $pose = $idle.mainline.key[0]
    $bones = @{}
    foreach ($ref in $pose.bone_ref) {
        $parent = if ($ref.HasAttribute('parent')) { $bones[$ref.parent] } else { @{X=0;Y=0;Angle=0;SX=1;SY=1} }
        $key = @($idle.timeline[[int]$ref.timeline].key)[[int]$ref.key]
        $bones[$ref.id] = Get-Transform $key.bone $parent
    }
    $image = [Drawing.Bitmap]::new(128,128)
    $g = [Drawing.Graphics]::FromImage($image)
    try {
        $g.InterpolationMode = 'HighQualityBicubic'
        foreach ($ref in $pose.object_ref | Sort-Object { [int]$_.z_index }) {
            $obj = @($idle.timeline[[int]$ref.timeline].key)[[int]$ref.key].object
            $file = $rig.spriter_data.folder.file[[int]$obj.file]
            if ($file.name -like '*PLACEHOLDER*') { continue }
            $transform = Get-Transform $obj $bones[$ref.parent]
            $part = [Drawing.Image]::FromFile("$dir/$($file.name)")
            try {
                $g.ResetTransform()
                $g.TranslateTransform(64,96)
                $g.ScaleTransform(0.46,0.46)
                $g.TranslateTransform($transform.X,(-$transform.Y))
                $g.RotateTransform((-$transform.Angle))
                $g.ScaleTransform($transform.SX,$transform.SY)
                $g.DrawImage($part,0,0,$part.Width,$part.Height)
            } finally { $part.Dispose() }
        }
        $g.Flush()
        Write-Layer $image 3 $X $Y 0
    } finally { $g.Dispose(); $image.Dispose() }
}

# Extract the left-to-right walkable chain from the first zone's polygon.
$terrain = ($map.objectgroup | Where-Object name -eq terrain).object
$points = foreach ($pair in $terrain.polygon.points.Split(' ')) {
    $a,$b = $pair.Split(',')
    [Drawing.PointF]::new(([double]$terrain.x+[double]$a),($height-[double]$terrain.y-[double]$b))
}
$floor = @()
for ($i=1; $i -lt $points.Count; $i++) {
    if ($points[$i].X -lt 0 -and $points[$i+1].X -gt 0) { $floor += $points[$i] }
    elseif ($floor.Count) { $floor += $points[$i] }
    if ($points[$i].X -ge $width) { break }
}
if ($floor.Count -lt 2 -or $floor.Count -gt 64) { throw 'Unsupported ground contour' }

function Write-Terrain {
    $top = 2 * [Math]::Ceiling((($floor.Y | Measure-Object -Maximum).Maximum + 64) / 2)
    $bottom = 2 * [Math]::Floor((($floor.Y | Measure-Object -Minimum).Minimum - 560) / 2)
    $image = [Drawing.Bitmap]::new(($width/2),(($top-$bottom)/2))
    $g = [Drawing.Graphics]::FromImage($image)
    $texture = [Drawing.Image]::FromFile("$art/Textures/BlueGrassTexture.png")
    $edge = [Drawing.Image]::FromFile("$art/Terrain/BlueGrass/Top.png")
    $brush = [Drawing.TextureBrush]::new($texture)
    try {
        $g.ScaleTransform(0.5,0.5)
        $g.InterpolationMode = 'HighQualityBicubic'
        [Drawing.PointF[]]$line = foreach ($p in $floor) { [Drawing.PointF]::new($p.X,($top-$p.Y)) }
        $polygon = $line + @([Drawing.PointF]::new($width,($top-$bottom)),[Drawing.PointF]::new(0,($top-$bottom)))
        $g.FillPolygon($brush,[Drawing.PointF[]]$polygon)
        for ($i=1; $i -lt $line.Count; $i++) {
            $p = $line[$i-1]
            $dx = $line[$i].X - $p.X
            $dy = $line[$i].Y - $p.Y
            $length = [Math]::Sqrt($dx*$dx+$dy*$dy)
            $state = $g.Save()
            $g.TranslateTransform($p.X,$p.Y)
            $g.RotateTransform(([Math]::Atan2($dy,$dx)*180/[Math]::PI))
            $copies = [Math]::Ceiling($length/$edge.Width)
            $span = $length / $copies
            for ($j=0; $j -lt $copies; $j++) {
                $g.DrawImage($edge,[Drawing.RectangleF]::new(($j*$span-4),(-$edge.Height/2),($span+8),$edge.Height))
            }
            $g.Restore($state)
        }
        $g.Flush()
        Write-Layer $image 2 ($width/2) (($top+$bottom)/2) 0
    } finally { $brush.Dispose(); $edge.Dispose(); $texture.Dispose(); $g.Dispose(); $image.Dispose() }
}

$stream = [IO.MemoryStream]::new()
$writer = [IO.BinaryWriter]::new($stream)
try {
    $writer.Write([Text.Encoding]::ASCII.GetBytes('SQM1'))
    $meta = ($map.objectgroup | Where-Object name -eq meta).properties.property
    $gravity = [double]($meta | Where-Object name -eq gravity).value
    foreach ($field in $width,$height,(-$gravity),$floor.Count) { $writer.Write([uint16]$field) }
    foreach ($point in $floor) {
        $writer.Write([uint16]($point.X+32768))
        $writer.Write([uint16]$point.Y)
    }
    $sky = ($meta | Where-Object name -eq background).value
    Write-Decor "Backgrounds/$sky" 1 0 0 0
    foreach ($layer in $map.objectgroup) {
        $z = [double]($layer.properties.property | Where-Object name -eq depth).value
        foreach ($obj in $layer.object) {
            $x = [double]$obj.x + [double]$obj.width/2
            $y = $height - [double]$obj.y - [double]$obj.height/2
            if ($obj.type -eq 'decor') {
                $repeat = ($obj.properties.property | Where-Object name -eq 'repeat-x').value
                $kind = if ($repeat -eq 'true') { 4 } else { 2 }
                Write-Decor "Decor/$($obj.name)" $kind $x $y $z ([double]$obj.rotation) ([double]$obj.width) ([double]$obj.height)
            } elseif ($obj.type -eq 'terrain') { Write-Terrain }
            elseif ($obj.name -eq 'squally') { Write-Player $x $y }
        }
    }
    if ($stream.Length -ge 33554432) { throw 'Zone exceeds the map staging buffer' }
    [IO.File]::WriteAllBytes((Join-Path $dest 'zone-1-0.sqm'),$stream.ToArray())
} finally { $writer.Dispose(); $stream.Dispose() }
