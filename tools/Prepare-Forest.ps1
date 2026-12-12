param([string]$Resources = $env:SQUALLY_RESOURCES)
if (!$Resources) { $Resources = "$PSScriptRoot/../../Squally/Resources" }
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. "$PSScriptRoot/Hexus.ps1"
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
}
$art = (Resolve-Path "$Resources/Private/Platformer").Path
$dest = Join-Path $PSScriptRoot '../squally/build'
$staging = Join-Path $PSScriptRoot "forest/build"
New-Item -ItemType Directory -Force -Path $dest,$staging | Out-Null

# Stage the map records and unique BGRA images for the Omega encoder.
# References retain their one-based texture ID and eight-byte stamp.
function Write-Layer([Drawing.Bitmap]$Image, $Kind, $X, $Y, $Z, $Scale = 1) {
    $bytes = Get-Pixels $Image
    $digest = $hash.ComputeHash($bytes)
    $key = "$($Image.Width)x$($Image.Height):" + [Convert]::ToBase64String($digest)
    $reference = $textures.ContainsKey($key)
    if ($reference) {
        $Kind += 32768
    } else {
        if ($textures.Count -ge 4095) { throw 'Too many forest sprites' }
        $textures[$key] = $textures.Count + 1
    }
    foreach ($field in $Kind,$Image.Width,$Image.Height,($Scale*1024),($X+32768),($Y+32768),($Z+32768),$textures[$key]) {
        $writer.Write([uint16]$field)
    }
    # Keep the first eight digest bytes so a stale reference cannot silently
    # resolve to another texture of the same size from a different build.
    $writer.Write($digest,0,8)
    if (!$reference) { $writer.Write($bytes) }
}

function Get-Pixels([Drawing.Bitmap]$Image) {
    $rect = [Drawing.Rectangle]::new(0,0,$Image.Width,$Image.Height)
    $bits = $Image.LockBits($rect, 'ReadOnly', 'Format32bppArgb')
    try {
        $bytes = [byte[]]::new(4 * $Image.Width * $Image.Height)
        [Runtime.InteropServices.Marshal]::Copy($bits.Scan0,$bytes,0,$bytes.Length)
    } finally { $Image.UnlockBits($bits) }
    return ,$bytes
}

function Write-Rgba([byte[]]$bytes) {
    for ($i=0; $i -lt $bytes.Length; $i+=4) {
        $blue = $bytes[$i]
        $bytes[$i] = $bytes[$i+2]
        $bytes[$i+2] = $blue
    }
    $writer.Write($bytes)
}

function Write-Decor($PathName, $Kind, $X, $Y, $Z, $Rotation = 0, $MapWidth = 0, $MapHeight = 0, $FlipY = $false) {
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
        if ($FlipY) { $image.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipY) }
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

# Resolve the SCML bone tree at each mainline key. The renderer expects
# centers, not Spriter pivots. The clips share the same Z-ordered timelines.
function Get-Parts($Clip, $Pose) {
    $bones = @{}
    foreach ($ref in $Pose.bone_ref) {
        $parent = if ($ref.HasAttribute('parent')) { $bones[$ref.parent] } else { @{X=0;Y=0;Angle=0;SX=1;SY=1} }
        $key = @($Clip.timeline[[int]$ref.timeline].key)[[int]$ref.key]
        $bones[$ref.id] = Get-Transform $key.bone $parent
    }
    foreach ($ref in $Pose.object_ref | Sort-Object { [int]$_.z_index }) {
        $timeline = $Clip.timeline[[int]$ref.timeline]
        $obj = @($timeline.key)[[int]$ref.key].object
        $file = $rig.spriter_data.folder.file[[int]$obj.file]
        $wand = !$Enemy -and $timeline.name -eq 'mainhand'
        if (!$wand -and $file.name -like '*PLACEHOLDER*') { continue }
        $parent = if ($ref.HasAttribute('parent')) { $bones[$ref.parent] } else { @{X=0;Y=0;Angle=0;SX=1;SY=1} }
        $part = Get-Transform $obj $parent
        $px = if ($obj.HasAttribute('pivot_x')) { [double]$obj.pivot_x } else { [double]$file.pivot_x }
        $py = if ($obj.HasAttribute('pivot_y')) { [double]$obj.pivot_y } else { [double]$file.pivot_y }
        $dx = (0.5-$px)*[double]$file.width*$part.SX
        $dy = (0.5-$py)*[double]$file.height*$part.SY
        $part.Path = "$dir/$($file.name)"
        if ($wand) {
            $part.Path = "$art/Items/Equipment/Weapons/Wands/WoodenWand.png"
            $dy -= 16
        }
        $angle = $part.Angle * [Math]::PI / 180
        $part.X += $dx*[Math]::Cos($angle) - $dy*[Math]::Sin($angle)
        $part.Y += $dx*[Math]::Sin($angle) + $dy*[Math]::Cos($angle)
        $part.Wand = $wand
        $part
    }
}

function Write-Motion([string]$Actor, $Mage = $false, $Inverted = $false, $Pacing = $false) {
    $Enemy = $Actor -ne 'squally'
    $dir = if ($Enemy) { "$art/Entities/Misc/EndianForest/TrainingDummy" } else { "$art/Entities/Squally" }
    $names = if ($Enemy) { 'Idle','Walk','AttackCast','Death' } else { 'Idle','Walk','Jump','AttackOverworldPunch' }
    if ($Mage) {
        $group = if ($Actor -eq 'luna') { 'BallmerPeaks' } elseif ($Actor -eq 'lycan') { 'EndianForest' } else { 'Mages' }
        $dir = "$art/Entities/Npcs/$group/$Actor"
        if ($Actor -eq 'guano') { $dir = "$art/Entities/Helpers/EndianForest/Guano" }
        $names = if ($Pacing) { 'Idle','Walk' } else { 'Idle' }
    }
    if ($Actor -eq 'troll') {
        $dir = "$art/Entities/Enemies/EndianForest/Troll"
        $names = 'Idle','ThrowItem','Attack','Death'
    }
    if ($Actor -eq 'orc') {
        $dir = "$art/Entities/Enemies/EndianForest/OrcGrunt"
        $names = 'Idle','ThrowItem','Attack','Death'
    }
    [xml]$rig = Get-Content "$dir/Animations.scml" -Raw
    $clips = @(foreach ($name in $names) {
        $rig.spriter_data.entity.animation | Where-Object name -eq $name
    })
    $parts = @(Get-Parts $clips[0] $clips[0].mainline.key[0])
    $format = if ($Mage -and $clips.Count -eq 2) { 'SQAW' } elseif ($Mage) { 'SQAI' } elseif ($Actor -in 'orc','troll') { 'SQA3' } else { 'SQA2' }
    $writer.Write([Text.Encoding]::ASCII.GetBytes($format))
    $writer.Write([uint16]$parts.Count)
    foreach ($part in $parts) {
        $image = [Drawing.Bitmap]::new($part.Path)
        try {
            if ($Inverted) { $image.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipY) }
            foreach ($field in $image.Width,$image.Height,$part.Wand) { $writer.Write([uint16]$field) }
            Write-Rgba (Get-Pixels $image)
        } finally { $image.Dispose() }
    }
    foreach ($clip in $clips) {
        # Spriter permits a terminal pose exactly at the end of a non-looping
        # clip. SQA2 uses an exclusive upper bound for all key times.
        $duration = [Math]::Max([int]$clip.length, 1 + [int]$clip.mainline.key[-1].time)
        $writer.Write([uint16]$duration)
        $writer.Write([uint16]$clip.mainline.key.Count)
        $order = $parts
        if ($format -eq 'SQA3') {
            $order = @(Get-Parts $clip $clip.mainline.key[0])
            $indices = @($order | ForEach-Object { [Array]::IndexOf($parts.Path,$_.Path) })
            if ($indices.Count -ne $parts.Count -or ($indices | Sort-Object -Unique).Count -ne $parts.Count -or $indices -contains -1) {
                throw "Invalid sprite order for $Actor $($clip.name)"
            }
            foreach ($index in $indices) { $writer.Write([byte]$index) }
        }
        foreach ($key in $clip.mainline.key) {
            $writer.Write([uint16]$key.time)
            $pose = @(Get-Parts $clip $key)
            if ($pose.Count -ne $parts.Count) { throw 'Part count changed' }
            for ($i=0; $i -lt $parts.Count; $i++) {
                $p = $pose[$i]
                if ($order[$i].Path -ne $p.Path) { throw 'Part order changed' }
                if ($Inverted) { $p.Angle = -$p.Angle; $p.Y = -$p.Y }
                $degrees = (($p.Angle % 360) + 360) % 360
                foreach ($field in ($p.X*64+32768),($p.Y*64+32768),($p.SX*4096),($p.SY*4096),($degrees*100)) {
                    $writer.Write([uint16]$field)
                }
            }
        }
    }
}
function Write-Hint($X, $Y, $Label = 'Press Space to attack.', $Kind = 6) {
    $image = [Drawing.Bitmap]::new(208,48)
    $g = [Drawing.Graphics]::FromImage($image)
    $font = [Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    $brush = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(225,29,22,44))
    $format = [Drawing.StringFormat]::new()
    try {
        $g.SmoothingMode = 'AntiAlias'
        $g.TextRenderingHint = 'AntiAliasGridFit'
        $g.FillRectangle($brush,0,0,208,39)
        $g.FillPolygon($brush,[Drawing.Point[]]@([Drawing.Point]::new(95,39),[Drawing.Point]::new(113,39),[Drawing.Point]::new(104,48)))
        $format.Alignment = 'Center'
        $format.LineAlignment = 'Center'
        $g.DrawString($Label, $font, [Drawing.Brushes]::White, [Drawing.PointF]::new(104,19), $format)
        $g.Flush()
        Write-Layer $image $Kind $X $Y 0
    } finally { $format.Dispose(); $brush.Dispose(); $font.Dispose(); $g.Dispose(); $image.Dispose() }
}

# Overlay pages use a fixed screen-space rectangle. Text comes from the
# same localized quest strings as the C++ intro.
function Write-Dialogue([string]$Speaker, [string]$Line, [string]$Portrait, [string]$Foot, [int]$Kind = 13) {
    $panelHeight = if ($Kind -in 34,43) { 148 } else { 108 }
    $image = [Drawing.Bitmap]::new(784,$panelHeight)
    $g = [Drawing.Graphics]::FromImage($image)
    $face = [Drawing.Image]::FromFile("$art/Entities/$Portrait/Emblem.png")
    $bodySize = if ($Kind -eq 54) { 16 } else { 18 }
    $font = [Drawing.Font]::new('Segoe UI',$bodySize,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
    $nameFont = [Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    $small = [Drawing.Font]::new('Segoe UI',13,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
    try {
        $g.Clear([Drawing.Color]::FromArgb(236,24,19,40))
        $g.InterpolationMode = 'HighQualityBicubic'
        $g.TextRenderingHint = 'AntiAliasGridFit'
        $g.FillRectangle([Drawing.Brushes]::Goldenrod,0,0,784,2)
        $g.DrawImage($face,14,14,80,80)
        $g.DrawString($Speaker,$nameFont,[Drawing.Brushes]::Gold,108,12)
        if ($Kind -in 34,43) {
            $box = [Drawing.RectangleF]::new(108,38,660,78)
            if ($g.MeasureString($Line,$font,660).Height -gt $box.Height) { throw "Guild dialogue overflows: $Line" }
            $g.DrawString($Line,$font,[Drawing.Brushes]::White,$box)
        } elseif ($Kind -eq 54) {
            $box = [Drawing.RectangleF]::new(108,32,660,46)
            if ($g.MeasureString($Line,$font,660).Height -gt $box.Height) { throw "Guano dialogue overflows: $Line" }
            $g.DrawString($Line,$font,[Drawing.Brushes]::White,$box)
        } else { $g.DrawString($Line,$font,[Drawing.Brushes]::White,108,38) }
        $g.DrawString($Foot,$small,[Drawing.Brushes]::LightSteelBlue,108,($panelHeight-33))
        $g.Flush()
        Write-Layer $image $Kind 0 0 0
    } finally { $small.Dispose(); $nameFont.Dispose(); $font.Dispose(); $face.Dispose(); $g.Dispose(); $image.Dispose() }
}

function Write-PuzzlePanel([string]$InputText, [string]$Hint, [int]$Kind = 20, [string]$Group = '') {
    $image = [Drawing.Bitmap]::new(520,218)
    $g = [Drawing.Graphics]::FromImage($image)
    $font = [Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
    $code = [Drawing.Font]::new('Consolas',23,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    $small = [Drawing.Font]::new('Segoe UI',13,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    try {
        $g.Clear([Drawing.Color]::FromArgb(250,10,26,32))
        $g.TextRenderingHint = 'AntiAliasGridFit'
        $g.FillRectangle([Drawing.Brushes]::SpringGreen,0,0,520,3)
        $title = if ($Kind -eq 22) { 'HEALING EFFECT' } else { 'FOREST TRAPS' }
        $task = if ($Kind -eq 22) { 'Reverse the effect to drain health with each pulse.' } else { 'Pause the corridor timers for 12 seconds.' }
        if ($Group -eq 'Fortitude') {
            $title = 'FORTITUDE'
            $task = 'The shield subtracts 3 from each hit. Make it add 3.'
        }
        if ($Kind -eq 24) {
            $title = "$Group SWINGS"
            $task = 'Choose an angle for 20 seconds. Left / Right changes group.'
        }
        $g.DrawString("HACKER MODE     /     $title",$small,[Drawing.Brushes]::SpringGreen,24,18)
        $g.DrawString($task,$font,[Drawing.Brushes]::White,24,48)
        $g.FillRectangle([Drawing.Brushes]::Black,26,84,468,46)
        $g.DrawString("> $InputText",$code,[Drawing.Brushes]::SpringGreen,38,93)
        $g.DrawString($Hint,$font,[Drawing.Brushes]::White,24,140)
        $g.DrawString('Enter   Apply          Backspace   Edit          Tab   Cancel',$small,[Drawing.Brushes]::LightSteelBlue,24,182)
        Write-Layer $image $Kind 0 0 0
    } finally { $small.Dispose(); $code.Dispose(); $font.Dispose(); $g.Dispose(); $image.Dispose() }
}

function Write-Battle([bool]$Orc, [bool]$Troll = $false) {
    $key = if ($Orc) { 'orc-grunt' } else { 'training-dummy' }
    $tag = if ($Orc) { 26 } else { 21 }
    $gate = if ($Orc) { 'edge-lantern-gate' } else { 'edge-portal' }
    $trigger = $map.objectgroup.object | Where-Object { $_.name -eq 'trigger' -and $_.properties.property.value -contains "spot-$key" }
    $enemy = $map.objectgroup.object | Where-Object name -eq $key
    $door = $map.objectgroup.object | Where-Object name -eq $gate
    if ($Troll) {
        $tag = 51
        $enemy = $map.objectgroup.object | Where-Object name -eq 'troll'
        if (!$enemy -or $enemy.properties.property.value -notcontains 'fight-troll') { throw 'Missing prison troll' }
        # The prison uses proximity aggro. Give Scrappy an approach band.
        $trigger = @{ x = [double]$enemy.x-800; width = 500; y = 0; height = $height }
    } elseif (!$trigger -or !$enemy -or ($enemy.properties.property | Where-Object name -eq 'send-event').value -ne 'event-door-open' -or
        ($door.properties.property | Where-Object name -eq 'listen-event').value -ne 'event-door-open') { throw "Missing $key door event" }
    $top = $height - [double]$trigger.y
    $anchor = if ($Troll) { $floor[0].Y } else { $height-[double]$enemy.y-[double]$enemy.height/2 }
    foreach ($field in $tag,$trigger.x,([double]$trigger.x+[double]$trigger.width),($top-[double]$trigger.height),$top,([double]$enemy.x+[double]$enemy.width/2),$anchor) {
        $writer.Write([uint16][double]$field)
    }
    $intro = "$Resources/../Data/Strings/Platformer/Quests/EndianForest/Intro"
    $page = if ($Orc) { 'V_OrcGruntSpotted' } else { 'N_TrainingDummySpotted' }
    $line = (Get-Content "$intro/$page.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en
    if ($Troll) { $line = 'The troll has Fortitude. Try changing how much damage it takes.' }
    Write-Dialogue 'Scrappy' $line 'Helpers/EndianForest/Scrappy' 'Move closer to begin.' 22
    $line = (Get-Content "$intro/Z_HackerModeCombat.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en.Replace('%s1','Tab')
    $split = $line.LastIndexOf('Press')
    Write-Dialogue 'Scrappy' $line.Substring(0,$split) 'Helpers/EndianForest/Scrappy' $line.Substring($split) 22
    # Only the short editable line changes between keystrokes.
    $words = if ($Orc) { 'inc','d_','de_','dec','Retry' } else { 'add','s_','su_','sub','Retry' }
    Write-BattleWords $words
    $heal = if ($Orc) { 'Flask     /     +1' } else { 'Training Heal     /     +255' }
    $drain = if ($Orc) { 'Flask     /     -1' } else { 'Training Heal     /     -255' }
    $title = if ($Troll) { 'Prison Troll' } elseif ($Orc) { 'Orc Grunt' } else { 'Cursed Training Dummy' }
    $victory = if ($Troll) { 'Victory     /     Troll defeated' } else { 'Victory     /     East exit unlocked' }
    Write-BattleLabels @('Your turn     /     Space to punch',$heal,$drain,$victory,$title)
    Write-HealthPip
    Write-PuzzlePanel '' 'Change add to sub or inc to dec.' 22
    if ($Orc) { Write-Decor 'Items/Consumables/Potions/HealthFlaskIncrement' 22 0 0 0 }
    if ($Troll) {
        Write-BattleWords @('sub','a_','ad_','add','Retry')
        Write-PuzzlePanel '     damage, 3' 'Type ADD to reverse the effect.' 22 'Fortitude'
        Write-BattleLabels @('Fortitude   -3     /     Tab to edit','Fortitude   +3     /     Reversed')
        Write-Decor 'FX/Auras/DefendAura' 22 0 0 0
        Write-BattleLabels @('Squally','Defeated     /     Returning...')
        Write-HealthPip ([Drawing.Color]::MediumPurple)
    }
}

function Write-BattleWords($words) {
    foreach ($text in $words) {
        $image = [Drawing.Bitmap]::new(96,36)
        $g = [Drawing.Graphics]::FromImage($image)
        $code = [Drawing.Font]::new('Consolas',23,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
        try {
            $g.TextRenderingHint = 'AntiAliasGridFit'
            $g.DrawString($text,$code,[Drawing.Brushes]::SpringGreen,0,0)
            Write-Layer $image 22 0 0 0
        } finally { $code.Dispose(); $g.Dispose(); $image.Dispose() }
    }
}

function Write-BattleLabels($labels) {
    foreach ($mode in $labels) {
        $image = [Drawing.Bitmap]::new(300,44)
        $g = [Drawing.Graphics]::FromImage($image)
        $font = [Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
        try {
            $g.Clear([Drawing.Color]::FromArgb(234,10,26,32))
            $g.TextRenderingHint = 'AntiAliasGridFit'
            $g.DrawString($mode,$font,[Drawing.Brushes]::White,14,7)
            Write-Layer $image 22 0 0 0
        } finally { $font.Dispose(); $g.Dispose(); $image.Dispose() }
    }
}

function Write-HealthPip($Color = [Drawing.Color]::Coral) {
    $image = [Drawing.Bitmap]::new(15,6)
    $g = [Drawing.Graphics]::FromImage($image)
    try { $g.Clear($Color); Write-Layer $image 22 0 0 0 }
    finally { $g.Dispose(); $image.Dispose() }
}

function Write-Corridor {
    $trigger = $map.objectgroup.object | Where-Object { $_.name -eq 'trigger' -and $_.properties.property.value -contains 'teach-hacker-mode' }
    if (!$trigger) { throw 'Missing tutorial trigger' }
    $top = $height - [double]$trigger.y
    foreach ($field in 18,$trigger.x,($top-[double]$trigger.height),([double]$trigger.x+[double]$trigger.width),$top,0,0) {
        $writer.Write([uint16][double]$field)
    }
    Write-Decor 'Objects/Traps/DartLauncher/CANON' 20 0 0 0
    Write-Decor 'Objects/Traps/DartLauncher/WHEEL' 20 0 0 0
    Write-Decor 'Objects/Traps/DartTripodLauncher/DART' 20 0 0 0
    $line = (Get-Content "$Resources/../Data/Strings/Platformer/Quests/EndianForest/Intro/J_TrapAhead.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en
    Write-Dialogue 'Scrappy' $line 'Helpers/EndianForest/Scrappy' 'Tab   Open hacker mode' 20
    foreach ($text in '_','n_','no_','nop') {
        Write-PuzzlePanel $text 'Type nop to make each timer do nothing.'
    }
    Write-PuzzlePanel '_' 'Try again. Type N, O, P in order, then press Enter.'
    Write-Status 20
}

function Write-Swings {
    foreach ($part in 'PendulumBlade/Neck','PendulumBlade/Chain','PendulumBlade/Blade','MechanicalFlail/Joint','MechanicalFlail/Shaft','MechanicalFlail/STEEL-BALL') {
        Write-Decor "Objects/Traps/$part" 24 0 0 0
    }
    Write-PuzzlePanel '' 'Try 90 degrees to point the ceiling swings up.' 24 'CEILING'
    Write-PuzzlePanel '' 'Point the floor swings down. Try 270 degrees.' 24 'FLOOR'
    foreach ($text in '0','1','2','3','4','5','6','7','8','9','Enter 0 to 359','Tab    Adjust swing angles') {
        $digit = $text.Length -eq 1
        $w = if ($digit) { 18 } else { 252 }
        $size = if ($digit) { 23 } else { 16 }
        $image = [Drawing.Bitmap]::new($w,36)
        $g = [Drawing.Graphics]::FromImage($image)
        $font = [Drawing.Font]::new('Consolas',$size,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
        try {
            if (!$digit) { $g.Clear([Drawing.Color]::FromArgb(240,10,26,32)) }
            $g.TextRenderingHint = 'AntiAliasGridFit'
            $g.DrawString($text,$font,[Drawing.Brushes]::SpringGreen,0,4)
            Write-Layer $image 24 0 0 0
        } finally { $font.Dispose(); $g.Dispose(); $image.Dispose() }
    }
    Write-Status 24
}

function Write-Status([int]$Kind) {
    Write-Dialogue 'Squally' 'Returning to the last checkpoint...' 'Squally' 'Health depleted' $Kind
    $modes = if ($Kind -eq 24) { 'Health','Ceiling angle','Floor angle' } else { 'Health','Timers paused' }
    foreach ($mode in $modes) {
        $image = [Drawing.Bitmap]::new(226,44)
        $g = [Drawing.Graphics]::FromImage($image)
        $font = [Drawing.Font]::new('Segoe UI',13,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
        try {
            $g.Clear([Drawing.Color]::FromArgb(230,10,26,32))
            $g.DrawString($mode,$font,[Drawing.Brushes]::White,10,3)
            Write-Layer $image $Kind 0 0 0
        } finally { $font.Dispose(); $g.Dispose(); $image.Dispose() }
    }
    foreach ($color in [Drawing.Color]::Coral,[Drawing.Color]::SpringGreen) {
        $image = [Drawing.Bitmap]::new(11,10)
        $g = [Drawing.Graphics]::FromImage($image)
        try { $g.Clear($color); Write-Layer $image $Kind 0 0 0 }
        finally { $g.Dispose(); $image.Dispose() }
    }
}

function Write-Encounter {
    $objects = ($map.objectgroup | Where-Object name -eq objects).object
    $zone = $objects | Where-Object { $_.name -eq 'trigger' -and $_.properties.property.value -contains 'meet-scrappy' }
    $stop = $objects | Where-Object { $_.name -eq 'cinematic-marker' -and $_.properties.property.value -contains 'scrappy-stop' }
    if (!$zone -or !$stop) { throw 'Missing meet-scrappy trigger or marker' }
    $top = $height - [double]$zone.y
    foreach ($field in 11, $zone.x, ($top-[double]$zone.height), ([double]$zone.x+[double]$zone.width), $top,
        ([double]$stop.x+[double]$stop.width/2), ($height-[double]$stop.y-[double]$stop.height/2)) {
        $writer.Write([uint16][double]$field)
    }
    $strings = "$Resources/../Data/Strings/Platformer/Quests/EndianForest/Intro"
    foreach ($key in 'A_YoureAlive','B_DistressBeacon','C_WhoYouAre','Ellipsis','D_GetYouPatched') {
        if ($key -eq 'Ellipsis') {
            Write-Dialogue 'Squally' '...' 'Squally' 'Space or Enter to continue'
        } else {
            $text = (Get-Content "$strings/$key.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en
            Write-Dialogue 'Scrappy' $text 'Helpers/EndianForest/Scrappy' 'Space or Enter to continue'
        }
    }
    Write-Dialogue 'Party' 'Scrappy joined the party!' 'Helpers/EndianForest/Scrappy' 'New objective   /   Head to town'
}

function Write-Terrain {
    $top = 2 * [Math]::Ceiling((($floor.Y | Measure-Object -Maximum).Maximum + 64) / 2)
    # The eye sits 176 + 140 units above the floor. With a 540-unit
    # half-view the lowest visible row is 224 below the lowest floor,
    # unless the eye hits the top clamp. Leave 16 units for rounding.
    $lowest = ($floor.Y | Measure-Object -Minimum).Minimum
    $bottom = 2 * [Math]::Floor(([Math]::Min($lowest-224,$height-1080)-16) / 2)
    $image = [Drawing.Bitmap]::new(($width/2),(($top-$bottom)/2))
    $g = [Drawing.Graphics]::FromImage($image)
    $texture = [Drawing.Image]::FromFile("$art/Textures/BlueGrassTexture.png")
    $edge = [Drawing.Image]::FromFile("$art/Terrain/BlueGrass/Top.png")
    $brush = [Drawing.TextureBrush]::new($texture)
    try {
        $g.ScaleTransform(0.5,0.5)
        $g.InterpolationMode = 'HighQualityBicubic'
        [Drawing.PointF[]]$line = foreach ($p in $outline) { [Drawing.PointF]::new($p.X,($top-$p.Y)) }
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

# The lower boundary of each overhead polygon is a chain of right-to-left
# edges. Clip the raster to the highest reachable camera view.
function Write-Overhang($Object) {
    $vertices = foreach ($pair in $Object.polygon.points.Split(' ')) {
        $a,$b = $pair.Split(',')
        [Drawing.PointF]::new(([double]$Object.x+[double]$a),($height-[double]$Object.y-[double]$b))
    }
    $left = [Math]::Floor(($vertices.X | Measure-Object -Minimum).Minimum) - 32
    $right = [Math]::Min($width+64,($vertices.X | Measure-Object -Maximum).Maximum + 32)
    $bottom = [Math]::Floor(($vertices.Y | Measure-Object -Minimum).Minimum) - 48
    $top = ($floor.Y | Measure-Object -Maximum).Maximum + 1360
    $w = [int][Math]::Ceiling(($right-$left)/2)
    $h = [int][Math]::Ceiling(($top-$bottom)/2)
    $image = [Drawing.Bitmap]::new($w,$h)
    $g = [Drawing.Graphics]::FromImage($image)
    $texture = [Drawing.Image]::FromFile("$art/Textures/BlueGrassTexture.png")
    $brush = [Drawing.TextureBrush]::new($texture)
    $edge = [Drawing.Image]::FromFile("$art/Terrain/BlueGrass/Bottom.png")
    try {
        $g.ScaleTransform(0.5,0.5)
        [Drawing.PointF[]]$points = foreach ($p in $vertices) { [Drawing.PointF]::new(($p.X-$left),($bottom+2*$h-$p.Y)) }
        $g.FillPolygon($brush,$points)
        for ($i=0; $i -lt $vertices.Count; $i++) {
            $a = $vertices[$i]
            $b = $vertices[($i+1)%$vertices.Count]
            if ($b.X -ge $a.X -or $b.X -gt $width -or ($b.Y -gt $top -and $a.Y -gt $top)) { continue }
            $dx = $a.X-$b.X
            $dy = $b.Y-$a.Y
            if ($dx -lt 10) { continue }
            foreach ($field in 15,$b.X,$b.Y,$a.X,$a.Y,0,0) { $writer.Write([uint16]$field) }
            $state = $g.Save()
            $g.TranslateTransform(($b.X-$left),($bottom+2*$h-$b.Y))
            $g.RotateTransform(([Math]::Atan2($dy,$dx)*180/[Math]::PI))
            $length = [Math]::Sqrt($dx*$dx+$dy*$dy)
            $n = [Math]::Ceiling($length/$edge.Width)
            $span = $length/$n
            for ($j=0; $j -lt $n; $j++) {
                $g.DrawImage($edge,[Drawing.RectangleF]::new(($j*$span-2),(-$edge.Height/2),($span+4),$edge.Height))
            }
            $g.Restore($state)
        }
        $g.Flush()
        Write-Layer $image 2 ($left+$w) ($bottom+$h) 0
    } finally { $edge.Dispose(); $brush.Dispose(); $texture.Dispose(); $g.Dispose(); $image.Dispose() }
}

# One periodic wave tile serves all five decorative water planes. Leave a
# little transparent space above the crest and fade the body over 192 units.
function Write-Water($Object, $X, $Y, $Z) {
    if (($Object.properties.property | Where-Object name -eq 'disable-physics').value -ne 'true') {
        throw 'Interactive water needs liquid collision'
    }
    $h = [int][Math]::Ceiling([double]$Object.height / 2)
    $image = [Drawing.Bitmap]::new(512,($h+6))
    $g = [Drawing.Graphics]::FromImage($image)
    $surface = [Drawing.Color]::FromArgb(212,105,190,206)
    $body = [Drawing.Color]::FromArgb(64,98,186,209)
    $brush = [Drawing.Drawing2D.LinearGradientBrush]::new([Drawing.Point]::new(0,6),[Drawing.Point]::new(0,102),$surface,$body)
    $fill = [Drawing.SolidBrush]::new($body)
    $line = [Drawing.Pen]::new([Drawing.Color]::FromArgb(220,162,229,236),1.5)
    try {
        $g.SmoothingMode = 'AntiAlias'
        [Drawing.PointF[]]$wave = foreach ($i in -2..514) {
            $phase = $i * 2 * [Math]::PI / 512
            [Drawing.PointF]::new($i,(6 + 2.3*[Math]::Sin(3*$phase) + 1.4*[Math]::Sin(7*$phase) + 0.6*[Math]::Sin(13*$phase)))
        }
        $g.FillRectangle($fill,0,102,512,($h-96))
        $poly = $wave + @([Drawing.PointF]::new(514,102),[Drawing.PointF]::new(-2,102))
        $brush.WrapMode = 'TileFlipY'
        $g.FillPolygon($brush,[Drawing.PointF[]]$poly)
        $g.DrawLines($line,$wave)
        $g.Flush()
        Write-Layer $image 29 $X ($Y+6) $Z
    } finally { $line.Dispose(); $fill.Dispose(); $brush.Dispose(); $g.Dispose(); $image.Dispose() }
}

function Write-BackdropTerrain($Object, $Z) {
    $castle = $Object.name -eq 'castle'
    $style = if ($castle) { 'Castle' } else { 'BlueGrass' }
    $w = if ($castle) { [int][Math]::Ceiling([double]$Object.width/2) } else { [int][Math]::Ceiling(($width-[double]$Object.x+640)/2) }
    $h = if ($castle) { [int][Math]::Ceiling([double]$Object.height/2) } else { 180 }
    $image = [Drawing.Bitmap]::new($w,($h+32))
    $g = [Drawing.Graphics]::FromImage($image)
    $texture = [Drawing.Image]::FromFile("$art/Textures/${style}Texture.png")
    $edge = [Drawing.Image]::FromFile("$art/Terrain/$style/Top.png")
    $brush = [Drawing.TextureBrush]::new($texture)
    try {
        $g.ScaleTransform(0.5,0.5)
        $g.InterpolationMode = 'HighQualityBicubic'
        $g.FillRectangle($brush,0,64,($w*2),($h*2))
        for ($i=0; $i -lt $w*2; $i+=$edge.Width) {
            $g.DrawImage($edge,$i,[int](64-$edge.Height/2),$edge.Width,$edge.Height)
        }
        $g.Flush()
        Write-Layer $image 2 ([double]$Object.x+$w) ($height-[double]$Object.y-$h+32) $Z
    } finally { $brush.Dispose(); $edge.Dispose(); $texture.Dispose(); $g.Dispose(); $image.Dispose() }
}

function Write-PrisonSurface($Object, $X, $Y, $Z) {
    $style = switch ($Object.name) {
        'brick-interior' { 'BrickInterior' }
        'ruins-thick' { 'Ruins' }
        default { $Object.name }
    }
    $w = [double]$Object.width
    $h = [double]$Object.height
    if ($Object.polygon) {
        $points = foreach ($pair in $Object.polygon.points.Split(' ')) {
            $a,$b = $pair.Split(',')
            [Drawing.PointF]::new([double]$a,[double]$b)
        }
        $w = ($points.X | Measure-Object -Maximum).Maximum
        $h = ($points.Y | Measure-Object -Maximum).Maximum
        $X += $w/2
        $Y -= $h/2
    }
    $texture = [Drawing.Image]::FromFile("$art/Textures/${style}Texture.png")
    $brush = [Drawing.TextureBrush]::new($texture)
    $scale = if ($Z -lt 0) { 2 } else { 1 }
    $image = [Drawing.Bitmap]::new([int][Math]::Ceiling($w/(2*$scale)),[int][Math]::Ceiling($h/(2*$scale)))
    $g = [Drawing.Graphics]::FromImage($image)
    try {
        $g.ScaleTransform((0.5/$scale),(0.5/$scale))
        if ($Object.polygon) { $g.FillPolygon($brush,[Drawing.PointF[]]$points) }
        else { $g.FillRectangle($brush,0,0,($image.Width*2*$scale),($image.Height*2*$scale)) }
        $g.Flush()
        Write-Layer $image 2 $X $Y $Z $scale
    } finally { $g.Dispose(); $image.Dispose(); $brush.Dispose(); $texture.Dispose() }
}

function Write-Marble($Object, $X, $Y, $Z) {
    # Distant steps project to a fraction of the screen. Reduce them before packing.
    $scale = if ($Z -le -1024) { 3 } elseif ($Z -le -320) { 2 } else { 1 }
    $w = [int][Math]::Ceiling([double]$Object.width/(2*$scale))
    $h = [int][Math]::Ceiling([double]$Object.height/(2*$scale))
    $image = [Drawing.Bitmap]::new($w,$h)
    $g = [Drawing.Graphics]::FromImage($image)
    try {
        $g.ScaleTransform((0.5/$scale),(0.5/$scale))
        $g.InterpolationMode = 'HighQualityBicubic'
        $right = $w*2*$scale
        $bottom = $h*2*$scale
        $g.FillRectangle($marbleBrush,0,0,$right,$bottom)
        foreach ($side in 'Left','Right') {
            $edge = $marble[$side]
            $offset = if ($side -eq 'Left') { 0 } else { $right-$edge.Width }
            for ($i=0; $i -lt $bottom; $i+=$edge.Height) {
                $g.DrawImage($edge,$offset,$i,$edge.Width,$edge.Height)
            }
        }
        foreach ($side in 'Top','Bottom') {
            $edge = $marble[$side]
            $offset = if ($side -eq 'Top') { 0 } else { $bottom-$edge.Height }
            for ($i=0; $i -lt $right; $i+=$edge.Width) {
                $g.DrawImage($edge,$i,$offset,$edge.Width,$edge.Height)
            }
        }
        $g.Flush()
        if (($Object.properties.property | Where-Object name -eq 'flip-y').value -eq 'true') { $image.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipY) }
        Write-Layer $image 2 $X $Y $Z $scale
    } finally { $g.Dispose(); $image.Dispose() }
}

function Read-GuildString($Key) {
    $base = "$Resources/../Data/Strings/Platformer"
    $line = (Get-Content "$base/$Key.json" -Raw -Encoding UTF8 | ConvertFrom-Json).en
    if (!$line) { throw "Missing English text for $Key" }
    return $line
}

function Write-Welcome($Actor) {
    $speaker = Read-GuildString 'Entities/Names/Npcs/EndianForest/Marcel'
    $scrappy = Read-GuildString 'Entities/Names/Helpers/EndianForest/Scrappy'
    $sarude = Read-GuildString 'Entities/Names/Npcs/DataMines/Sarude'
    $folder = 'Quests/EndianForest/HexusGauntlet/Marcel'
    $lines = @(
        (Read-GuildString "$folder/A_WelcomeToMagesGuild")
        (Read-GuildString "$folder/B_BroadcastedAndSent").Replace('%s1',$scrappy)
        (Read-GuildString "$folder/C_SpeakToSarude").Replace('%s1',$sarude)
    )
    $objective = (Read-GuildString 'Objectives/EndianForest/EF_TalkToSarude').Replace('%s1',$sarude)
    if ($Actor -eq 'sarude') {
        $speaker = $sarude
        $hexus = Read-GuildString '../Hexus/Hexus'
        $folder = 'Quests/EndianForest/HexusGauntlet/Sarude'
        # TalkToSarude omits the unused C_ShipAttacked line.
        $lines = foreach ($key in 'A_CallForHelp','Ellipses','B_DoYouRemember','D_OnlyYou','E_YouNeedTraining',
            'F_ToBeginYouMustLearnHexus','G_HexusIsAGameWhere','H_WhoeverMastersHexus','I_PortalToGauntlet') {
            if ($key -eq 'Ellipses') { Read-GuildString $key }
            else { (Read-GuildString "$folder/$key").Replace('%s1',$hexus) }
        }
        $objective = (Read-GuildString 'Objectives/EndianForest/EF_BeatGauntlet').Replace('%s1',$sarude).Replace('%s2',$hexus)
    }
    Write-Hint 0 0 "V   Talk to $speaker" 34
    for ($i=0; $i -lt $lines.Count; $i++) {
        $reply = $Actor -eq 'sarude' -and $i -eq 1
        $name = if ($reply) { 'Squally' } else { $speaker }
        $portrait = if ($reply) { 'Squally' } else { "Npcs/Mages/$Actor" }
        Write-Dialogue $name $lines[$i] $portrait "$($i+1) / $($lines.Count)     Space or Enter to continue" 34
    }
    Write-Objective $objective 34
}

function Write-Objective($objective, $kind) {
    $image = [Drawing.Bitmap]::new(340,78)
    $g = [Drawing.Graphics]::FromImage($image)
    $font = [Drawing.Font]::new('Segoe UI',15,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
    $label = [Drawing.Font]::new('Segoe UI',13,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    try {
        $g.Clear([Drawing.Color]::FromArgb(226,24,19,40))
        $g.TextRenderingHint = 'AntiAliasGridFit'
        $g.FillRectangle([Drawing.Brushes]::Goldenrod,0,0,3,78)
        $g.DrawString('OBJECTIVE',$label,[Drawing.Brushes]::Gold,14,7)
        $g.DrawString($objective,$font,[Drawing.Brushes]::White,[Drawing.RectangleF]::new(13,26,316,48))
        $g.Flush()
        Write-Layer $image $kind 0 0 0
    } finally { $label.Dispose(); $font.Dispose(); $g.Dispose(); $image.Dispose() }
}

function Write-Mage($Object, $X, $Y, $Z) {
    $inverted = ($Object.properties.property | Where-Object name -eq 'flip-y').value -eq 'true'
    $scale = if ($Object.name -in 'igneus','sarude') { 538 } else { 512 }
    if (($Object.properties.property | Where-Object name -eq 'flip-x').value -eq 'true') { $scale += 32768 }
    $offset = if ($inverted) { 64 } else { -64 }
    $start = $stream.Position
    $kind = if ($Object.name -eq 'lycan') { 55 } else { 32 }
    if ($Zone -eq 6 -and $Object.name -eq 'alder' -and $Object.properties.property.value -contains 'beat-tutorial-A') { $kind = 38 }
    if ($Zone -eq 7 -and $Object.name -eq 'aster' -and $Object.properties.property.value -contains 'beat-tutorial-B') { $kind = 39 }
    if ($Zone -eq 8 -and $Object.name -eq 'necron' -and $Object.properties.property.value -contains 'beat-tutorial-C') { $kind = 40 }
    if ($Zone -eq 9 -and $Object.name -eq 'igneus' -and $Object.properties.property.value -contains 'beat-tutorial-D') { $kind = 41 }
    if ($Object.name -in 'marcel','sarude') {
        $quest = if ($Object.name -eq 'sarude') { 'talk-to-sarude' } else { 'mages-guild' }
        $props = $Object.properties.property
        if ($quest -notin (($props | Where-Object name -eq quest).value -split ',') -or
            'pacing' -notin (($props | Where-Object name -eq components).value -split ',')) { throw "Missing $quest quest or pacing" }
        $kind = 33
    }
    foreach ($field in $kind,0,0,$scale,($X+32768),($Y+$offset+32768),($Z+32768)) { $writer.Write([uint16]$field) }
    $pace = 'pacing' -in (($Object.properties.property | Where-Object name -eq components).value -split ',')
    Write-Motion $Object.name $true $inverted ($pace -or ($Zone -eq 10 -and $Object.name -eq 'merlin'))
    $end = $stream.Position
    $stream.Position = $start+2
    $writer.Write([uint32]($end-$start-14))
    $stream.Position = $end
    if ($kind -eq 33) { Write-Welcome $Object.name }
}

# The source portal clips frost particles to a 96-unit radius and halves X.
function Write-FrostPortal($X, $Y) {
    $image = [Drawing.Bitmap]::new(56,104)
    $g = [Drawing.Graphics]::FromImage($image)
    $edge = [Drawing.Pen]::new([Drawing.Color]::MidnightBlue,3)
    $arc = [Drawing.Pen]::new([Drawing.Color]::FromArgb(185,124,231,255),2)
    $path = [Drawing.Drawing2D.GraphicsPath]::new()
    $path.AddEllipse(4,4,48,96)
    $ice = [Drawing.Drawing2D.PathGradientBrush]::new($path)
    try {
        $ice.CenterColor = [Drawing.Color]::LightCyan
        $ice.SurroundColors = [Drawing.Color[]]@([Drawing.Color]::Blue)
        $g.SmoothingMode = 'AntiAlias'
        foreach ($frame in 0..15) {
            $g.Clear([Drawing.Color]::Transparent)
            $g.FillPath($ice,$path)
            $g.DrawPath($edge,$path)
            $g.SetClip($path)
            for ($i=0; $i -lt 4; $i++) {
                $g.DrawArc($arc,(7+4*$i),(10+8*$i),(42-8*$i),(84-16*$i),($frame*22.5+$i*105),150)
            }
            foreach ($i in 0..31) {
                $px = ($i*23)%48+4
                $py = 100-(($i*37+$frame*6)%96)
                $g.FillEllipse([Drawing.Brushes]::White,$px,$py,2,3)
            }
            $g.ResetClip()
            $g.Flush()
            Write-Layer $image 35 $X $Y 0
        }
    } finally { $ice.Dispose(); $path.Dispose(); $arc.Dispose(); $edge.Dispose(); $g.Dispose(); $image.Dispose() }
}

function Write-Door($Object, $X, $Y) {
    $target = ($Object.properties.property | Where-Object name -eq map).value
    $transition = ($Object.properties.property | Where-Object name -eq transition).value
    if ($Zone -eq 3 -and $target -eq 'MagesGuild/Mages_Guild' -and $transition -eq 'main') {
        $to = 4
        $hint = 'V   Enter Mages Guild'
    } elseif ($Zone -eq 3 -and $target -eq 'EndianForest/Town_Main' -and $transition -eq 'main') {
        if (($Object.properties.property | Where-Object name -eq 'item-required').value -ne 'town-key') { throw 'Unexpected town lock' }
        $to = 11
        $hint = 'V   Enter Elbridge'
        Write-Hint $X $Y 'Town Key required' 44
    } elseif ($Zone -eq 11 -and $target -eq 'EndianForest/Zone_1_3' -and $transition -eq 'town') {
        $to = 3
        $hint = 'V   Return to the forest'
    } elseif ($Zone -eq 4 -and $target -eq 'EndianForest/Zone_1_3' -and $transition -eq 'mages') {
        $to = 3
        $hint = 'V   Return to the forest'
    } elseif ($Zone -eq 4 -and $target -eq 'MagesGuild/Mages_Gauntlet_Entrance' -and $transition -eq 'main') {
        $to = 5
        $hint = 'V   Ascend the stairs'
    } elseif ($Zone -eq 4 -and $target -eq 'MagesGuild/Mages_Prison' -and $transition -eq 'main') {
        if (($Object.properties.property | Where-Object name -eq 'item-required').value -ne 'mages-guild-prison-key') { throw 'Unknown prison key' }
        $to = 10
        $hint = 'V   Enter the prison'
        Write-Hint $X $Y 'Prison key required' 44
        Write-Hint $X $Y 'V   Use the prison key' 45
    } elseif ($Zone -eq 10 -and $target -eq 'MagesGuild/Mages_Guild' -and $transition -eq 'prison') {
        $to = 4
        $hint = 'V   Return to the hall'
    } elseif ($Zone -eq 5 -and $target -eq 'MagesGuild/Mages_Guild' -and $transition -eq 'gauntlet') {
        $to = 4
        $hint = 'V   Return to the hall'
    } elseif ($Zone -eq 5 -and $target -eq 'MagesGuild/Mages_Gauntlet_1' -and $transition -eq 'main') {
        $to = 6
        $hint = 'V   Enter the gauntlet'
        Write-FrostPortal $X $Y
    } elseif ($Zone -in 6,7,8 -and $target -eq "MagesGuild/Mages_Gauntlet_$($Zone-4)" -and $transition -eq 'main') {
        $to = $Zone+1
        $hint = 'V   Next challenge'
        Write-FrostPortal $X $Y
    } elseif ($Zone -eq 9 -and $target -eq 'MagesGuild/Mages_Gauntlet_Entrance' -and $transition -eq 'gauntlet') {
        $to = 5
        $hint = 'V   Return to Sarude'
        Write-FrostPortal $X $Y
    } else { return }
    $top = $height-[double]$Object.y
    foreach ($field in 30,$Object.x,($top-[double]$Object.height),([double]$Object.x+[double]$Object.width),$top,$to,0) {
        $writer.Write([uint16][double]$field)
    }
    Write-Hint $X $Y $hint 31
}

function Write-Zone([int]$Zone) {
    $name = switch ($Zone) {
        4 { 'MagesGuild/Mages_Guild' }
        5 { 'MagesGuild/Mages_Gauntlet_Entrance' }
        6 { 'MagesGuild/Mages_Gauntlet_1' }
        7 { 'MagesGuild/Mages_Gauntlet_2' }
        8 { 'MagesGuild/Mages_Gauntlet_3' }
        9 { 'MagesGuild/Mages_Gauntlet_4' }
        10 { 'MagesGuild/Mages_Prison' }
        11 { 'EndianForest/Town_Main' }
        default { "EndianForest/Zone_1_${Zone}" }
    }
    [xml]$tmx = Get-Content "$Resources/Public/Platformer/Maps/$name.tmx" -Raw
    $map = $tmx.map
    $width = [int]$map.width * [int]$map.tilewidth
    $height = [int]$map.height * [int]$map.tileheight
    # Extract the left-to-right walkable chain from the ground's polygon.
    $terrain = @(($map.objectgroup | Where-Object name -eq terrain).object)[0]
    if ($Zone -eq 10) {
        $terrain = $map.objectgroup.object | Where-Object id -eq '962'
        if ($terrain.name -ne 'marble') { throw 'Missing prison floor' }
    }
    if ($Zone -eq 11) {
        # The west landing ends at the first vertical wind shaft.
        $shaft = $map.objectgroup.object | Where-Object id -eq '684'
        if ($shaft.name -ne 'wind' -or $terrain.id -ne '945') { throw 'Missing Elbridge landing' }
        $width = [int]$shaft.x
    }
    $points = if ($terrain.polygon) {
        foreach ($pair in $terrain.polygon.points.Split(' ')) {
            $a,$b = $pair.Split(',')
            [Drawing.PointF]::new(([double]$terrain.x+[double]$a),($height-[double]$terrain.y-[double]$b))
        }
    } else {
        $y = $height-[double]$terrain.y
        $right = $width-64
        if ($Zone -eq 10) {
            # The marble floor ends inside the right wall.
            $wall = $map.objectgroup.object | Where-Object id -eq '1076'
            if (!$wall -or [double]$wall.x+[double]$wall.width -lt $right) { throw 'Missing prison wall' }
            $right = [double]$wall.x
        }
        if ([double]$terrain.x -gt 64 -or [double]$terrain.x+[double]$terrain.width -lt $right) { throw 'Floor does not cover walkable bounds' }
        [Drawing.PointF]::new(0,$y)
        [Drawing.PointF]::new($width,$y)
    }
    $floor = @()
    if ($points.Count -eq 2) { $floor = $points }
    for ($i=0; $points.Count -gt 2 -and $i -lt $points.Count-1; $i++) {
        if ($points[$i].X -lt 0 -and $points[$i+1].X -gt 0) { $floor += $points[$i] }
        elseif ($floor.Count) { $floor += $points[$i] }
        if ($points[$i].X -ge $width) { break }
    }
    $outline = $floor
    # Preserve the TMX silhouette for painting. For collisions collapse any
    # inward-facing cliff to a one-pixel drop at the lip of the upper floor.
    $floor = @()
    for ($i=0; $i -lt $outline.Count; $i++) {
        $p = $outline[$i]
        if ($floor.Count -and $p.X -le $floor[-1].X) {
            $lip = $floor[-1]
            while ($i+1 -lt $outline.Count -and $outline[$i+1].X -le $lip.X) { $i++ }
            if ($outline[$i].Y -ge $lip.Y) { throw 'Unsupported upward fold' }
            $p = [Drawing.PointF]::new(($lip.X+1),$outline[$i].Y)
        }
        $floor += $p
    }
    if ($floor.Count -lt 2 -or $floor.Count -gt 64) { throw 'Unsupported ground contour' }

    $stream = [IO.MemoryStream]::new()
    $writer = [IO.BinaryWriter]::new($stream)
    try {
        $writer.Write([Text.Encoding]::ASCII.GetBytes('SQB1'))
        $meta = ($map.objectgroup | Where-Object name -eq meta).properties.property
        $gravity = [double]($meta | Where-Object name -eq gravity).value
        foreach ($field in $width,$height,(-$gravity),$floor.Count) { $writer.Write([uint16]$field) }
        foreach ($point in $floor) {
            $writer.Write([uint16]($point.X+32768))
            $writer.Write([uint16]$point.Y)
        }
        $sky = ($meta | Where-Object name -eq background).value
        Write-Decor "Backgrounds/$sky" 1 0 0 0
        if ($Zone -lt 4) {
            $edgeName = if ($Zone -eq 3) { 'edge-lantern-gate' } else { 'edge-portal' }
            $portal = $map.objectgroup.object | Where-Object name -eq $edgeName
            $props = $portal.properties.property
            $target = ($props | Where-Object name -eq 'map').value
            $entry = ($props | Where-Object name -eq 'transition').value
            $locked = [bool]($props | Where-Object name -eq 'listen-event')
            $destination = @(1,2,1,2)[$Zone]
            $direction = ($props | Where-Object name -eq 'direction').value
            if ($Zone -eq 3 -and ($props | Where-Object name -eq 'flip-x').value -eq 'true') { $direction = 'left' }
            if ($target -ne "EndianForest/Zone_1_$destination" -or $entry -ne @('main','right','left','left')[$Zone] -or
                ($direction -eq 'left') -ne ($Zone -ge 2)) { throw 'Unknown forest route' }
            $route = [int]$locked
            if ($direction -eq 'left') { $route += 2 }
            $top = $height - [double]$portal.y
            foreach ($field in 14,([Math]::Max(0.0,[double]$portal.x)),($top-[double]$portal.height),([double]$portal.x+[double]$portal.width),$top,$destination,$route) {
                $writer.Write([uint16][double]$field)
            }
        }
        if ($Zone -eq 0) {
            Write-Encounter
            # Shared effect frames occupy sprite handles only, never scene nodes.
            $frames = @(Get-ChildItem "$art/FX/ExplosionNormal/Explosion_*.png" | Sort-Object Name)
            if ($frames.Count -ne 16) { throw 'Expected 16 cage explosion frames' }
            foreach ($frame in $frames) { Write-Decor "FX/ExplosionNormal/$($frame.BaseName)" 10 0 0 0 }
        }
        if ($Zone -eq 1) {
            Write-Corridor
            Write-Battle $false
        }
        if ($Zone -eq 3) {
            $town = $map.objectgroup.object | Where-Object { $_.name -eq 'spawn' -and $_.properties.property.value -contains 'town' }
            if (!$town) { throw 'Missing town return spawn' }
            foreach ($field in 57,([double]$town.x+[double]$town.width/2),0,0,0,0,0) { $writer.Write([uint16]$field) }
        }
        if ($Zone -in 1,2,3,4,5) {
            $back = if ($Zone -ge 4) { 'gauntlet' } elseif ($Zone -eq 3) { 'mages' } else { 'left' }
            $return = $map.objectgroup.object | Where-Object { $_.name -eq 'spawn' -and $_.properties.property.value -contains $back }
            if (!$return) { throw 'Missing return spawn' }
            foreach ($field in 23,([double]$return.x+[double]$return.width/2),0,0,0,0,0) { $writer.Write([uint16]$field) }
        }
        if ($Zone -eq 4) {
            $entry = $map.objectgroup.object | Where-Object { $_.name -eq 'spawn' -and $_.properties.property.value -contains 'prison' }
            if (!$entry) { throw 'Missing prison return spawn' }
            foreach ($field in 46,([double]$entry.x+[double]$entry.width/2),0,0,0,0,0) { $writer.Write([uint16]$field) }
        }
        if ($Zone -eq 2) { Write-Swings; Write-Battle $true }
        if ($Zone -eq 10) { Write-Battle $true $true }
        if ($Zone -in 1,2,3,11) {
            $heal = @(Get-ChildItem "$art/FX/Heal/Heal_*.png" | Sort-Object Name)
            if ($heal.Count -ne 23) { throw 'Expected 23 life stone frames' }
            foreach ($frame in $heal) { Write-Decor "FX/Heal/$($frame.BaseName)" 16 0 0 0 }
        }
        foreach ($layer in $map.objectgroup) {
            $z = [double]($layer.properties.property | Where-Object name -eq depth).value
            # Foreground cells need the source z-fade component before they can cover the player.
            if ($Zone -eq 10 -and $z -gt 0) { continue }
            foreach ($obj in $layer.object) {
                $x = [double]$obj.x + [double]$obj.width/2
                $y = $height - [double]$obj.y - [double]$obj.height/2
                if ($Zone -eq 11) {
                    if ($z -gt 0 -or [double]$obj.x -ge $width -or [double]$obj.y -lt 4500 -or [double]$obj.y -gt 6000) { continue }
                    if ($obj.type -eq 'terrain' -and $obj.name -ne 'blue-grass') { continue }
                    if ($obj.name -eq 'lantern-gate' -and $z -eq 0) {
                        Write-Decor 'Objects/Doors/LanternGate/LanternLeft' 2 ($x-128) ($y+24) 0
                        Write-Decor 'Objects/Doors/LanternGate/LanternRight' 2 ($x+128) ($y+24) 0
                    }
                }
                if ($Zone -eq 10 -and ($obj.type -eq 'texture' -or ($obj.type -eq 'terrain' -and $obj.name -ne 'marble'))) {
                    Write-PrisonSurface $obj $x $y $z
                } elseif ($obj.type -eq 'texture' -and $obj.name -eq 'marble') {
                    $wall = [Drawing.Bitmap]::new([int]($obj.width/2),[int]($obj.height/2))
                    $graphics = [Drawing.Graphics]::FromImage($wall)
                    try {
                        $graphics.ScaleTransform(0.5,0.5)
                        $graphics.FillRectangle($marbleBrush,0,0,($wall.Width*2),($wall.Height*2))
                        $graphics.Flush()
                        Write-Layer $wall 2 $x $y $z
                    } finally { $graphics.Dispose(); $wall.Dispose() }
                } elseif ($obj.type -eq 'decor') {
                    # The moving gate replaces the fixed bars over Guano's cell.
                    if ($Zone -eq 10 -and $obj.id -eq '1049') { continue }
                    # Each 749-unit cell fits one 759-unit panel. Infinite tiling
                    # would draw the neighboring bars over the opening gate.
                    if ($Zone -eq 10 -and $obj.name -eq 'Generic/Background/Jail') {
                        Write-Decor "Decor/$($obj.name)" 2 $x $y $z
                        continue
                    }
                    $repeat = ($obj.properties.property | Where-Object name -eq 'repeat-x').value
                    $kind = if ($repeat -eq 'true') { 4 } else { 2 }
                    $flipY = ($obj.properties.property | Where-Object name -eq 'flip-y').value -eq 'true'
                    Write-Decor "Decor/$($obj.name)" $kind $x $y $z ([double]$obj.rotation) ([double]$obj.width) ([double]$obj.height) $flipY
                } elseif ($obj.type -eq 'terrain') {
                    if ($obj.name -eq 'marble') { Write-Marble $obj $x $y $z }
                    elseif ($obj.id -eq $terrain.id) { Write-Terrain }
                    elseif ($Zone -in 3,11) { Write-BackdropTerrain $obj $z }
                    else { Write-Overhang $obj }
                }
                elseif ($Zone -eq 3 -and $obj.name -eq 'lycan') {
                    if ($obj.properties.property.value -notcontains 'town-guard') { throw 'Missing town guard pool' }
                    Write-Mage $obj $x $y $z
                }
                elseif ($Zone -eq 10 -and $obj.name -eq 'mul-door') { Write-GuanoGate $obj $x $y }
                elseif ($obj.name -in 'portal','mage-portal') { Write-Door $obj $x $y }
                elseif ($Zone -ge 4 -and $obj.type -eq 'entity' -and $obj.name -ne 'squally') {
                    if ($Zone -eq 10 -and $obj.name -eq 'merlin') {
                        if ($obj.properties.property.value -notcontains 'troll-in-the-dungeon') { throw 'Missing Merlin quest' }
                        $markers = foreach ($tag in 'dialogue-pause','exit') {
                            $point = $map.objectgroup.object | Where-Object { $_.name -eq 'cinematic-marker' -and $_.properties.property.value -contains $tag }
                            if (!$point) { throw "Missing prison marker $tag" }
                            [double]$point.x+[double]$point.width/2
                        }
                        foreach ($field in 49,$markers[0],$markers[1],0,0,0,0) { $writer.Write([uint16]$field) }
                        $warning = Read-GuildString 'Quests/EndianForest/RescueGuano/Alder/A_TrollInTheDungeon'
                        Write-Dialogue 'Merlin' $warning 'Npcs/Mages/Merlin' '' 50
                    }
                    if ($Zone -ne 10 -or $obj.name -eq 'merlin') { Write-Mage $obj $x $y $z }
                }
                elseif ($obj.name -eq 'water') { Write-Water $obj $x $y $z }
                elseif ($obj.name -eq 'edge-lantern-gate' -and $Zone -eq 3) {
                    Write-Decor 'Objects/Doors/LanternGate/LanternLeft' 2 ($x+56) ($y+24) 0
                    Write-Decor 'Objects/Doors/LanternGate/LanternLeft' 2 ($x-40) ($y-8) 0
                }
                elseif ($obj.name -eq 'edge-lantern-gate') {
                    if (($obj.properties.property | Where-Object name -eq 'map').value -ne 'EndianForest/Zone_1_3') { throw 'Unexpected lantern route' }
                    $top = $height - [double]$obj.y
                    foreach ($field in 28,$obj.x,($top-[double]$obj.height),([double]$obj.x+[double]$obj.width),$top,3,1) {
                        $writer.Write([uint16][double]$field)
                    }
                    Write-Decor 'Objects/Doors/LanternGate/LanternRight' 27 ($x-40) ($y+24) 0
                    Write-Decor 'Objects/Doors/LanternGate/LanternRight' 27 ($x+56) ($y-8) 0
                }
                elseif ($obj.name -eq 'help-totem-hacking') {
                    Write-Decor 'Objects/Interactive/Help/HelpTotem' 5 $x $y 0
                    Write-Hint $x ($y+208) 'Tab for hacker mode'
                }
                elseif ($obj.name -in 'pendulum-blade','mechanical-flail') {
                    $up = $obj.name -eq 'mechanical-flail'
                    $reach = [double]$obj.height
                    $pivot = if ($up) { $y-$reach/2 } else { $y+$reach/2 }
                    foreach ($field in 25,$x,$pivot,$reach,$up,0,0) { $writer.Write([uint16][double]$field) }
                }
                elseif ($obj.name -eq 'dart-launcher') {
                    $angle = [int]($obj.properties.property | Where-Object name -eq 'fixed').value
                    $speed = [int]($obj.properties.property | Where-Object name -eq 'speed').value
                    if ($angle -notin -90,90) { throw 'Expected vertical forest trap' }
                    foreach ($field in 19,$x,$y,($angle -gt 0),$speed,$obj.id,0) { $writer.Write([uint16][double]$field) }
                }
                elseif ($obj.name -eq 'life-stone') {
                    $key = ($obj.properties.property | Where-Object name -eq 'transition').value
                    $id = switch ($key) {
                        'lifestone-spawn' { 1 }
                        'lifestone-spawn-2' { 2 }
                        default { throw "Unknown life stone transition $key" }
                    }
                    $spawn = @($map.objectgroup.object | Where-Object {
                        $_.name -eq 'spawn' -and ($_.properties.property | Where-Object name -eq 'transition').value -eq $key
                    })
                    if ($spawn.Count -ne 1) { throw "Missing or ambiguous life stone spawn $key" }
                    $sx = [double]$spawn[0].x + [double]$spawn[0].width/2
                    $sy = $height - [double]$spawn[0].y - [double]$spawn[0].height/2
                    foreach ($field in 17,$id,$x,$y,$sx,$sy,0) { $writer.Write([uint16]$field) }
                    Write-Decor 'Objects/Interactive/LifeStone' 2 $x ($y-12) 0
                }
                elseif ($obj.name -eq 'help-totem-attacking') {
                    Write-Decor 'Objects/Interactive/Help/HelpTotem' 5 $x $y 0
                    Write-Hint $x ($y+208)
                }
                elseif ($obj.name -eq 'breakable-cage') {
                    Write-Decor 'Objects/Breakables/CageBottom' 7 $x ($y-48) 0
                    Write-Decor 'Objects/Breakables/CageSide' 8 $x $y 0
                    Write-Decor 'Objects/Breakables/CageTop' 9 ($x-4) ($y+58) 0
                }
                elseif ($obj.name -eq 'scrappy') {
                    Write-Decor 'Entities/Helpers/EndianForest/Scrappy/Flybot' 12 $x $y 0
                }
                elseif ($obj.name -eq 'squally') {
                    if ($Zone -ge 1) {
                        $entrance = if ($Zone -in 1,4,5,6,7,8,9,10,11) { 'main' } else { 'right' }
                        $sources = if ($Zone -eq 11) { $map.objectgroup.object } else { $layer.object }
                        $spawn = $sources | Where-Object { $_.name -eq 'spawn' -and $_.properties.property.value -contains $entrance }
                        if (!$spawn) { throw "Missing spawn $entrance" }
                        $x = [double]$spawn.x + [double]$spawn.width/2
                        $y = $height - [double]$spawn.y - [double]$spawn.height/2
                        Write-Decor 'Entities/Helpers/EndianForest/Scrappy/Flybot' 12 $x $y 0
                    }
                    # The invisible spawn root owns the animated part span.
                    $root = [Drawing.Bitmap]::new(1,1)
                    try { Write-Layer $root 3 $x $y 0 } finally { $root.Dispose() }
                }
            }
        }
        if ($Zone -eq 11) {
            $elriel = Read-GuildString 'Entities/Names/Npcs/EndianForest/Elriel'
            Write-Objective (Read-GuildString 'Objectives/EndianForest/EF_FindElriel').Replace('%s1',$elriel) 42
        }
        if ($Zone -eq 5) { Write-Hexus 'Sarude' }
        if ($Zone -eq 6) { Write-Hexus 'Alder' }
        if ($Zone -eq 7) { Write-Hexus 'Aster' }
        if ($Zone -eq 8) { Write-Hexus 'Necron' }
        if ($Zone -eq 9) {
            Write-Hexus 'Igneus'
            $sarude = Read-GuildString 'Entities/Names/Npcs/DataMines/Sarude'
            $hexus = Read-GuildString '../Hexus/Hexus'
            Write-Objective (Read-GuildString 'Objectives/EndianForest/EF_BeatSarude').Replace('%s1',$sarude).Replace('%s2',$hexus) 42
        }
        if ($Zone -in 6,7,8,9) { Write-Hint 0 0 'R   Return to Sarude' 36 }
        if ($stream.Length -ge 33554432) { throw "Map size $($stream.Length) exceeds staging buffer" }
        $fileName = switch ($Zone) {
            4 { 'mages-guild.sqm' }
            5 { 'gauntlet-entrance.sqm' }
            6 { 'gauntlet-1.sqm' }
            7 { 'gauntlet-2.sqm' }
            8 { 'gauntlet-3.sqm' }
            9 { 'gauntlet-4.sqm' }
            10 { 'mages-prison.sqm' }
            11 { 'elbridge.sqm' }
            default { "zone-1-$Zone.sqm" }
        }
        [IO.File]::WriteAllBytes((Join-Path $staging "$fileName.bgra"),$stream.ToArray())
    } finally { $writer.Dispose(); $stream.Dispose() }
}

# IDs are local to this ordered set of maps, independent of the runtime
# sprite handles used by menus and animation rigs.
$textures = [Collections.Generic.Dictionary[string,int]]::new([StringComparer]::Ordinal)
$hash = [Security.Cryptography.SHA256]::Create()
try {
    Write-Zone 0
    Write-Zone 1
    Write-Zone 2
    Write-Zone 3
    $marble = @{}
    try {
        foreach ($side in 'Top','Bottom','Left','Right') { $marble[$side] = [Drawing.Image]::FromFile("$art/Terrain/Marble/$side.png") }
        $marble.Texture = [Drawing.Image]::FromFile("$art/Textures/MarbleTexture.png")
        $marbleBrush = [Drawing.TextureBrush]::new($marble.Texture)
        Write-Zone 4
        Write-Zone 5
        Write-Zone 6
        Write-Zone 7
        Write-Zone 8
        Write-Zone 9
        Write-Zone 10
        Write-Zone 11
    } finally {
        if ($marbleBrush) { $marbleBrush.Dispose() }
        foreach ($image in $marble.Values) { $image.Dispose() }
    }
} finally { $hash.Dispose() }

foreach ($name in 'squally','dummy','orc','troll','guano') {
    $stream = [IO.MemoryStream]::new()
    $writer = [IO.BinaryWriter]::new($stream)
    try {
        Write-Motion $name ($name -eq 'guano') $false ($name -eq 'guano')
        [IO.File]::WriteAllBytes((Join-Path $dest "$name.sqa"),$stream.ToArray())
    } finally { $writer.Dispose(); $stream.Dispose() }
}
