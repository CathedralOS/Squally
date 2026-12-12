param([string]$Resources = $env:SQUALLY_RESOURCES)
if (!$Resources) { $Resources = "$PSScriptRoot/../../Squally/Resources" }
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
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

# Geometry records carry local vertices and mark which segments need trim.
function Write-Surface($Style,$W,$H,$X,$Y,$Z,$Scale=1,$Points=@(),$Edges=@()) {
    foreach ($field in (4096+$Style),$W,$H,($Scale*1024),($X+32768),($Y+32768),($Z+32768),$Points.Count) {
        $writer.Write([uint16]$field)
    }
    for ($i=0; $i -lt $Points.Count; $i++) {
        $writer.Write([uint32](([double]$Points[$i].X+32768)*65536))
        $writer.Write([uint32](([double]$Points[$i].Y+32768)*65536))
        $writer.Write([byte]($Edges -contains $i))
    }
}

function Write-Decor($PathName, $Kind, $X, $Y, $Z, $Rotation = 0, $MapWidth = 0, $MapHeight = 0, $FlipY = $false) {
    # Retain the source's fractional map dimensions until the native
    # renderer knows the unscaled image size.
    $name = [Text.Encoding]::ASCII.GetBytes("$PathName.png")
    foreach ($field in ($Kind+8192),$name.Length,([int]$FlipY),0,($X+32768),($Y+32768),($Z+32768)) {
        $writer.Write([uint16]$field)
    }
    $writer.Write([uint32]($MapWidth*1000))
    $writer.Write([uint32]($MapHeight*1000))
    $writer.Write([uint32](360000+$Rotation*1000))
    $writer.Write($name)
}

# Bit 14 requests an Omega-rendered sequence at this place in the map.
function Write-Prompts($Kind, $Variant = 0, $X = 0, $Y = 0) {
    foreach ($field in ($Kind+16384),$Variant,0,1024,($X+32768),($Y+32768),32768) {
        $writer.Write([uint16]$field)
    }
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
    $battle = if ($Troll) { 2 } elseif ($Orc) { 1 } else { 0 }
    Write-Prompts 22 $battle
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
    Write-Prompts 20
}

function Write-Swings {
    foreach ($part in 'PendulumBlade/Neck','PendulumBlade/Chain','PendulumBlade/Blade','MechanicalFlail/Joint','MechanicalFlail/Shaft','MechanicalFlail/STEEL-BALL') {
        Write-Decor "Objects/Traps/$part" 24 0 0 0
    }
    Write-Prompts 24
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
    Write-Prompts 13
}

function Write-Terrain {
    $top = 2 * [Math]::Ceiling((($floor.Y | Measure-Object -Maximum).Maximum + 64) / 2)
    # The eye sits 176 + 140 units above the floor. With a 540-unit
    # half-view the lowest visible row is 224 below the lowest floor,
    # unless the eye hits the top clamp. Leave 16 units for rounding.
    $lowest = ($floor.Y | Measure-Object -Minimum).Minimum
    $bottom = 2 * [Math]::Floor(([Math]::Min($lowest-224,$height-1080)-16) / 2)
    $line = foreach ($p in $outline) { [Drawing.PointF]::new($p.X,($top-$p.Y)) }
    $polygon = $line + @([Drawing.PointF]::new($width,($top-$bottom)),[Drawing.PointF]::new(0,($top-$bottom)))
    Write-Surface 1 ($width/2) (($top-$bottom)/2) ($width/2) (($top+$bottom)/2) 0 1 $polygon (0..($line.Count-2))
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
    $points = foreach ($p in $vertices) { [Drawing.PointF]::new(($p.X-$left),($bottom+2*$h-$p.Y)) }
    $edges = @()
    for ($i=0; $i -lt $vertices.Count; $i++) {
        $a = $vertices[$i]
        $b = $vertices[($i+1)%$vertices.Count]
        if ($a.X-$b.X -lt 10 -or $b.X -gt $width -or ($b.Y -gt $top -and $a.Y -gt $top)) { continue }
        foreach ($field in 15,$b.X,$b.Y,$a.X,$a.Y,0,0) { $writer.Write([uint16]$field) }
        $edges += $i
    }
    Write-Surface 2 $w $h ($left+$w) ($bottom+$h) 0 1 $points $edges
}

function Write-Water($Object,$X,$Y,$Z) {
    if (($Object.properties.property | Where-Object name -eq 'disable-physics').value -ne 'true') {
        throw 'Interactive water needs liquid collision'
    }
    Write-Surface 13 512 ([Math]::Ceiling([double]$Object.height/2)+6) $X ($Y+6) $Z
}

function Write-BackdropTerrain($Object,$Z) {
    $castle = $Object.name -eq 'castle'
    $style = if ($castle) { 4 } else { 3 }
    $w = if ($castle) { [Math]::Ceiling([double]$Object.width/2) } else { [Math]::Ceiling(($width-[double]$Object.x+640)/2) }
    $h = if ($castle) { [Math]::Ceiling([double]$Object.height/2) } else { 180 }
    Write-Surface $style $w ($h+32) ([double]$Object.x+$w) ($height-[double]$Object.y-$h+32) $Z
}

function Write-PrisonSurface($Object,$X,$Y,$Z) {
    $style = @{marble=6;temple=7;castle=8;'brick-interior'=9;lava=10;'ruins-thick'=11;wood=12}[$Object.name]
    if (!$style) { throw "Unknown prison material $($Object.name)" }
    $w = [double]$Object.width
    $h = [double]$Object.height
    $points = @()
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
    $scale = if ($Z -lt 0) { 2 } else { 1 }
    Write-Surface $style ([Math]::Ceiling($w/(2*$scale))) ([Math]::Ceiling($h/(2*$scale))) $X $Y $Z $scale $points
}

function Write-Marble($Object,$X,$Y,$Z) {
    $scale = if ($Z -le -1024) { 3 } elseif ($Z -le -320) { 2 } else { 1 }
    $style = if (($Object.properties.property | Where-Object name -eq 'flip-y').value -eq 'true') { 15 } else { 5 }
    Write-Surface $style ([Math]::Ceiling([double]$Object.width/(2*$scale))) ([Math]::Ceiling([double]$Object.height/(2*$scale))) $X $Y $Z $scale
}

function Write-Mage($Object, $X, $Y, $Z) {
    $inverted = ($Object.properties.property | Where-Object name -eq 'flip-y').value -eq 'true'
    $scale = if ($Object.name -in 'igneus','sarude') { 538 } else { 512 }
    if (($Object.properties.property | Where-Object name -eq 'flip-x').value -eq 'true') { $scale += 32768 }
    $offset = if ($inverted) { 64 } else { -64 }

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
    # SQB6 stores a resident's source name and flags. The Omega packer
    # resolves its clips and writes the length-prefixed rig inline.
    $actor = [Text.Encoding]::ASCII.GetBytes($Object.name)
    $pace = 'pacing' -in (($Object.properties.property | Where-Object name -eq components).value -split ',')
    $flags = [int]$inverted
    if ($pace -or ($Zone -eq 10 -and $Object.name -eq 'merlin')) { $flags += 2 }
    foreach ($field in $kind,$actor.Length,$flags,$scale,($X+32768),($Y+$offset+32768),($Z+32768)) { $writer.Write([uint16]$field) }
    $writer.Write($actor)
    if ($kind -eq 33) { Write-Prompts 34 $Zone }
}

# The source portal clips frost particles to a 96-unit radius and halves X.
function Write-FrostPortal($X,$Y) {
    Write-Surface 14 56 104 $X $Y 0
}

function Write-Door($Object, $X, $Y) {
    $target = ($Object.properties.property | Where-Object name -eq map).value
    $transition = ($Object.properties.property | Where-Object name -eq transition).value
    if ($Zone -eq 3 -and $target -eq 'MagesGuild/Mages_Guild' -and $transition -eq 'main') {
        $to = 4
    } elseif ($Zone -eq 3 -and $target -eq 'EndianForest/Town_Main' -and $transition -eq 'main') {
        if (($Object.properties.property | Where-Object name -eq 'item-required').value -ne 'town-key') { throw 'Unexpected town lock' }
        $to = 11
        Write-Prompts 44 $to $X $Y
    } elseif ($Zone -eq 11 -and $target -eq 'EndianForest/Zone_1_3' -and $transition -eq 'town') {
        $to = 3
    } elseif ($Zone -eq 4 -and $target -eq 'EndianForest/Zone_1_3' -and $transition -eq 'mages') {
        $to = 3
    } elseif ($Zone -eq 4 -and $target -eq 'MagesGuild/Mages_Gauntlet_Entrance' -and $transition -eq 'main') {
        $to = 5
    } elseif ($Zone -eq 4 -and $target -eq 'MagesGuild/Mages_Prison' -and $transition -eq 'main') {
        if (($Object.properties.property | Where-Object name -eq 'item-required').value -ne 'mages-guild-prison-key') { throw 'Unknown prison key' }
        $to = 10
        Write-Prompts 44 $to $X $Y
        Write-Prompts 45 $to $X $Y
    } elseif ($Zone -eq 10 -and $target -eq 'MagesGuild/Mages_Guild' -and $transition -eq 'prison') {
        $to = 4
    } elseif ($Zone -eq 5 -and $target -eq 'MagesGuild/Mages_Guild' -and $transition -eq 'gauntlet') {
        $to = 4
    } elseif ($Zone -eq 5 -and $target -eq 'MagesGuild/Mages_Gauntlet_1' -and $transition -eq 'main') {
        $to = 6
        Write-FrostPortal $X $Y
    } elseif ($Zone -in 6,7,8 -and $target -eq "MagesGuild/Mages_Gauntlet_$($Zone-4)" -and $transition -eq 'main') {
        $to = $Zone+1
        Write-FrostPortal $X $Y
    } elseif ($Zone -eq 9 -and $target -eq 'MagesGuild/Mages_Gauntlet_Entrance' -and $transition -eq 'gauntlet') {
        $to = 5
        Write-FrostPortal $X $Y
    } else { return }
    $top = $height-[double]$Object.y
    foreach ($field in 30,$Object.x,($top-[double]$Object.height),([double]$Object.x+[double]$Object.width),$top,$to,0) {
        $writer.Write([uint16][double]$field)
    }
    Write-Prompts 31 ($Zone*16+$to) $X $Y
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
        $writer.Write([Text.Encoding]::ASCII.GetBytes('SQB6'))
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
                    Write-Surface 6 ($obj.width/2) ($obj.height/2) $x $y $z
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
                        Write-Prompts 50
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
                    Write-Prompts 6 1 $x ($y+208)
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
                    Write-Prompts 6 0 $x ($y+208)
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
                    Write-Surface 16 1 1 $x $y 0
                }
            }
        }
        if ($Zone -in 9,11) { Write-Prompts 42 $Zone }
        if ($Zone -in 6,7,8,9) { Write-Prompts 36 }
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
        [IO.File]::WriteAllBytes((Join-Path $staging "$fileName.geometry"),$stream.ToArray())
    } finally { $writer.Dispose(); $stream.Dispose() }
}

foreach ($zone in 0..11) { Write-Zone $zone }
