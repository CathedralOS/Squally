# Squally

An Omega port of Squally. The C++ game is the reference for gameplay.
The engine follows the Rust port's arena and handle design.

## Workspace

`Source/` contains the Omega workspace. Keeping the asset trees outside
that directory keeps them out of Omega’s source identity scan.

- `squally-engine` stores nodes by stable handle. Slot zero is null.
  Insertion accepts an existing parent or null and returns null on failure.
  Move spans in draw order to change layers without moving nodes.
- `squally-tests` exercises the engine in a headless application.
  A failed expectation traps.
- `squally` is the Windows x86-64 application. It opens the title menu.

## Build and test

Use a development build of Omega with workspace support. Tested on Windows
x86-64 with a local development compiler from checkout `8926c0b1bb671`.
The installed alpha.3 release predates this build syntax.

```powershell
omega --check Source/build.omg
omega run Source/squally-tests/build.omg
omega Source/squally-tests/build.omg
./Source/squally-tests/build/omega-program.exe
```

The initial arena holds 4,095 live nodes. It uses fixed inline storage until
the engine has a page allocator. World positions sum local translations for
up to 256 ancestors including the node itself. Sprite rotation and independent X/Y
scales apply to the node's own image. Children inherit translation.

## Software rendering

Use `sprites.upload` with straight RGBA bytes, a sprite arena and a writable
pixel pool. Keep that pool with its arena for the scene lifetime. Handles
start at one. Failed uploads return zero and leave the arena unchanged.

Set a node's sprite handle and opacity (255 for full strength). Both render
paths write to a caller-supplied row-major `0x00RRGGBB` buffer. They preserve
pixels behind transparent areas and support horizontal and vertical flips.

- `renderer.blit` takes top-left pixel coordinates with positive Y down.
- `renderer.render` takes an active camera. World coordinates use positive Y
  up. Each sprite is centered on its node's accumulated world position.
  A null camera node places the eye at the world origin. Parent translations
  also apply to the camera. Set `render_at_camera` on HUD nodes to position
  them relative to the screen center at 1:1 scale, independent of the eye.

`camera.orthographic` applies uniform zoom. `camera.perspective` defaults to
a vertical field of view of 60 degrees. Its scale is the camera zoom at
the eye's Z plane and falls to half that value one focal length behind it.
The renderer clips to the viewport and samples scaled sprites with nearest
neighbors. It snaps unit-scale sprites as a whole to preserve every texel.

On Windows x86-64 the 960 × 540 framebuffer is also the top-down
32-bit DIB. The application lends the renderer's unsigned pixel array
directly to GDI for the synchronous StretchDIBits call. The RGB channels
occupy the low 24 bits. The fourth byte is ignored.

## Play Endian Forest on Windows

Run these commands from the repository root with a development compiler.
The packers use `Resources/Public` and `Data/Strings` from this repository.
Place the private assets from your copy of Squally in `Resources/Private`.
That directory is ignored by Git and can be a separate checkout. The
packers expect `Resources/Private/Platformer` and `Resources/Private/UI`.
Keep private assets and generated packs out of the public repository.

To use a separate complete asset tree, set `SQUALLY_RESOURCES` to its
`Resources` directory. The forest packer looks for `Data/Strings` next
to that directory. If upgrading from the previous workspace layout,
copy your `omega-*.sqp` saves from `squally/build` into
`Source/squally/build` after compiling the game.

```powershell
omega run --tests Source/squally/build.omg
omega Source/squally/build.omg
omega Source/tools/menus/build.omg
./Source/tools/menus/build/omega-program.exe
omega Source/tools/forest/build.omg
./Source/tools/forest/build/omega-program.exe
omega Source/tools/smoke/build.omg
./Source/tools/smoke/build/omega-program.exe
Start-Process ./Source/squally/build/omega-program.exe -WorkingDirectory ./Source/squally/build
```

The app reads `title.rgba`, `save-select.rgba`, `squally.sqa`, `dummy.sqa`, `orc.sqa`,
`troll.sqa`, `guano.sqa`, `ogre.sqa`, `warrior.sqa`, `goblin.sqa`, `shaman.sqa`, `boar.sqa`, `swordsman.sqa`, `perceptron.sqa`, `bomber.sqa`,
`zone-1-0.sqm`, `zone-1-1.sqm`, `zone-1-2.sqm`, `zone-1-3.sqm`, `mages-guild.sqm`,
`gauntlet-entrance.sqm`, `gauntlet-1.sqm`, `gauntlet-2.sqm`, `gauntlet-3.sqm`,
`gauntlet-4.sqm`, `mages-prison.sqm`, `elbridge.sqm`, `gramps.sqm`,
`elbridge-rear.sqm`, `liana-entrance.sqm`, `liana.sqm`, `elbridge-upper.sqm`,
`elbridge-east.sqm`, `zone-2-0.sqm`, `zone-2-0-chest.sqm`, `zone-2-0-trail.sqm`,
`zone-2-1.sqm`, `zone-2-1-temple.sqm`, `zone-2-2.sqm`, `zone-2-3.sqm`, `zone-2-8.sqm`,
`zone-2-4.sqm`, `zone-2-5.sqm`, `zone-2-6.sqm`, `zone-2-6-rear.sqm`, `zone-2-7.sqm`, `sky-dock-1.sqm`, `mages-warp.sqm`, `zone-3-0.sqm`, `zone-3-1.sqm`, `zone-3-0-rear.sqm`, `zone-3-2.sqm`, `home-hut.sqm`, `zone-3-3.sqm`, `zone-3-4.sqm`, `zone-3-5.sqm` and `zone-3-6.sqm`
from its working directory. Game exit codes 30 through 59 identify a
map decoding failure for the first 30 maps in order. Code 70 identifies
Zone 2-7, code 71 identifies SkyDock_1 and code 72 identifies Mages_Warp.
Codes 73–81 identify the Fields, cavern, rear Fields, lake, hut, siege approach, wind tunnels, flooded chamber and upper grotto in that order. Codes 60 through 69
identify animation decoding failures in the order of the ten rig files.
The Omega menu packer uses Windows GDI+ to resize PNG layers and draw
English labels. It publishes each pack from a temporary file. Exit codes
4 and 6 indicate a rendering or input error for the title and selector
respectively. Codes 5 and 7 indicate a write error. The generated
files stay in the ignored build directory. No game artwork is included.

Click Story Mode or press Enter or Space. Choose any New Game slot to
enter Endian Forest. Move with A/D or the left/right arrows. Jump with
W or Up. Press Space to punch. Escape goes back one screen and closes the
game from the title. Rerun the Omega menu packer
after upgrading from SQS1 or SQS2.

New games start at the TMX spawn. Leaving the forest with Escape or
closing its window saves the active slot. Continue restores Squally on
the ground in the saved zone at the saved horizontal position, rounded to a logical pixel.
The three Omega files (`omega-1.sqp` through `omega-3.sqp`) live in the
working directory. Back them up before cleaning `Source/squally/build` if you
launch as shown above. The C++ and Rust saves are independent.

Unreadable or malformed slots display Save unavailable and cannot be
opened. Use the trash icon beside an occupied slot to open a numbered
confirmation. Cancel or Escape keeps the save. Accept permanently
deletes that slot and returns its row to New Game. If deletion fails,
the dialog stays open so you can retry or cancel.

Writes flush a temporary file before replacing the slot. If
Escape shows Save unavailable, check directory permissions and try
Escape again. Closing the window retries once and exits with code 13
if the write fails. Forced exits can lose progress since the last save.

The forest packer reads `Zone_1_0.tmx` through `Zone_1_3.tmx`, seven
guild maps, the three streets and eastern slope of `Town_Main.tmx`,
`Home_Gramps.tmx`, `Town_Liana_Entrance.tmx`, `Town_Liana.tmx` and the main path through the
horse and IOU ledges, the rear chest route and the high trail in `Zone_2_0.tmx`.
The lower exit connects to the road and both levels of the temple in `Zone_2_1.tmx`. The packer extracts the
floor and ceiling edges and prepares terrain and decor sprites. It reads
Spriter `Animations.scml` files for all eight
standalone characters and the residents embedded in the maps. It resolves
bone transforms and pivots one pose at a time, sharing part textures across
clips. Squally uses Idle, Walk, Jump, AttackOverworldPunch, Swim, SwimVertical,
AttackPunch and ThrowItem.
The importer
expects the current Spriter export format with contiguous timeline IDs,
ordered object references and fixed-point decimal attributes. Rebuild the
maps and motion packs together with the forest commands above. The packer
also reads English quest text from `Data/Strings` beside `Resources`.

Regenerate all 42 maps together after updating the packer. SQM4 assigns
a texture ID on first use in zone order. Later layers reference that ID
and retain their own transform. The loader checks dimensions and an
eight-byte fingerprint before reusing a sprite handle. Keep all
maps from the same build together. Profile saves are independent.

The Omega packer reads Tiled object groups directly from the source TMX
files. It keeps one map in memory and builds an ordered list of geometry,
art and gameplay records. It uses the original PNGs to draw terrain and
scenery, preserving scale, rotation, vertical flips and tile period. It also
renders water, frost portals, dialogue, objectives, combat and puzzle panels,
and the Hexus boards, cards and lessons.

Each pack is published from a temporary file. Exit codes 4 through 9
identify failures for Squally, the dummy, the orc, the troll, Guano and the ogre
in that order. Codes 10 through 34, 36 through 38 and 41 through 45
identify the failed map in load order. Code 31 also covers the Orc
Warrior rig. Codes 35, 39 and 40 cover the Goblin Warrior Pig,
Goblin Shaman and Goblin Grunt Boar rigs. Code 53 covers the Orc Bomber rig.
After correcting the source assets, rerun the forest packer to regenerate the full set.

SQM4 uses the top two bits of each record tag to select its payload.
`00` carries gameplay data, `01` carries raw RGBA, `10` references an existing
texture and `11` carries compressed pixels. The lower 14 bits identify the
object that receives the data. The compressed payload starts
with a 32-bit byte length followed by little-endian 16-bit packet headers.
The lower 15 bits count pixels. A clear high bit introduces literal RGBA
pixels. A set high bit introduces a 16-bit backward distance in pixels
within that sprite. Overlap is allowed. The packer keeps raw RGBA whenever
the encoded data and length prefix would take at least as much space.

Omega decodes directly into the unused tail of the pixel pool and copies
already premultiplied pixels for repeats. It publishes a handle only when
the input and destination both end exactly at a packet boundary. Compression reduces the
map files on disk. The renderer uses the same pixel layout as before.

The tutorial totem displays a hint on approach. Face the cage just to
its right and press Space at close range. The punch lasts 450 ms and
can break the cage between 200 and 350 ms. Each cage reuses its three
part nodes and a shared 16-frame effect. The base and side launch left
and the lid launches right. They land on terrain or platforms and stay
until you reenter the map. Walk into a piece to push it.

Continue right to meet Scrappy. Movement pauses during the encounter.
Lines advance automatically, or press Enter or Space to advance a line.
After joining, Scrappy follows Squally and the party notice points toward
town. Leaving during the scene restarts it on return.
Escape and window close save recruitment and zone progress.
Existing SQP1 saves load without Scrappy and upgrade to SQP2 on the first
save after recruitment or crossing into Zone 1-1. If an older save starts beyond the trigger, walk
back toward the center of the map to meet Scrappy.

Walk right through the east edge of Zone 1-0 to reach the main spawn
of Zone 1-1. This is a one-way transition. The second zone includes the
terrain, waterfall layers, foreground trees, two life stones and the
cursed training dummy. Rebuild the forest packs with the commands above
to include the return spawn and the third zone.

Walking into a life stone restores party health, loops the healing effect
and saves its linked spawn immediately. The next stone replaces the
checkpoint. Normal saves keep the checkpoint and update the position
used by Continue. Press R to return to the last stone in this build.
At zero health, Squally returns to the checkpoint after 1.5 seconds,
or to the zone spawn if no stone is active.

In Zone 1-1 Scrappy warns about the corridor ahead. Press Tab to pause
play and open the tutorial, type `nop`, then press Enter. Backspace
edits the answer. Escape or Tab cancels. The green bar shows how much
of the 12-second pause remains. Existing projectiles keep moving when
gameplay resumes. The pause applies to all 24 timers in this first
puzzle. The input accepts only the tutorial answer.

A hit costs four of Squally's sixteen health points and grants 0.75
seconds of protection. These are initial balance settings. Scrappy's
warning is recorded per profile. Health and temporary timer changes
reset on map entry.

Past the second stone, approach the dummy to enter combat. Press Space
to punch. Wait for seven healing pulses, then press Space again. On the
second cast, press Tab, type `sub` and press Enter. This reverses the
dummy's healing. Tab or Escape closes the editor without applying a change.
Victory unlocks the east exit and persists with the next profile save.
Leaving mid-battle restarts the encounter on Continue. Combat currently
runs in the forest. The separate combat map is pending.

After defeating the dummy, walk right into Zone 1-2. Walk left through
the west edge to return near the east exit of Zone 1-1. The save tracks
each zone's life stone separately. Activate the stone at the top of the
ridge before dropping to the lower path. Press R to get back up.

At the swings, press Tab to pause. Use Left for the ceiling group or
Right for the floor group. Enter an angle from 0 to 359 with the number
row or keypad, then press Enter. Backspace edits and Escape cancels.
Try 90 for the ceiling, then reopen the editor and enter 270 for the
floor. Each group has its own 20-second timer. The swings finish their
current arc before turning toward the new target, so wait for the path
to clear. Changes reset on respawn or map entry.

This build groups the five ceiling swings and four floor swings by type.
Each swing keeps its own timing and a contiguous span of scene nodes.
The animated endpoints drive circle and rotated rectangle collision tests.

On the lower path, press Space to punch the orc. When the flask appears,
press Tab to pause, type `dec` and press Enter. Each remaining pulse
removes one health point. Apply the edit before the first pulse to
reverse all eight. If the orc survives, wait for its counterattack and
press Space on your turn. The orc has 11 health and one flask. Squally
deals three damage per punch here. Counterattacks cycle through four,
three and five damage. These values and turn timing are provisional.

Winning lights the lantern gate. Walk right through it to reach the
Mages Guild approach in Zone 1-3. Walk left through the lanterns to
return to the ridge. The life stone west of the guild has its own
recall point. Five decorative water layers scroll at different speeds
using a shared wave texture. The map disables water physics. The castle
steps are scenery.

Stand in front of the guild doors and press V when the prompt appears.
Press V again at the moon door to return to the forest. Holding the key
will only cross once. Inside the guild, the staircases and distant
doors move in perspective. Marcel paces along the marble floor. He
selects targets within 512 logical pixels of his spawn using a repeatable
sequence. His walking speed is provisional.

Press V near Marcel to talk. Space or Enter advances one page at a
time. Leaving early restarts the conversation on your next interaction.
Finishing all three pages autosaves the objective to speak with Sarude.
The objective persists in the forest and the guild.

Walk to the first staircase and press V to reach the Gauntlet Entrance.
Marcel's conversation is optional. Press V near Sarude, then Space or
Enter to advance through the nine pages. Dismissing the last page
autosaves the new objective and opens the blue portal on the right.
Press V there to meet Alder and Necron in the first challenge room.

Press V near Alder to play the first Hexus lesson. Enter or Space
advances the explanation and S skips to the board. Alder has already
passed with 38 points. You have 7 points and three cards. Press 1, 2
or 3 to select a card, then Enter to play it. You can also click a
card and its highlighted row. Escape cancels a selection or leaves
the match. Press P to pass. After a loss, Enter resets the deal.

Winning autosaves and opens the right portal to Aster's room. Press V
to cross, then V near Aster to start the second lesson. You lead
28 to 12 with one life left. Press P for Last Stand. Aster replies
with Hex 7. Press Enter to clear the field and start the final round.
Binary 0 stays on the field. Unplayed cards stay in your hand.
Press 2 and Enter to play Decimal 15, then P to claim victory.
Spending 15 early leaves both hands empty. Pass to draw and press
Enter to try again.

Aster's portal leads to Necron and Luna. Press V near Necron for
the third lesson. Necron has passed at 38. You have 18 and two lives.
Press P to surrender this round and keep Binary 14. Press Enter to
start the final round. Necron plays Decimal 8. Press 1 and Enter to
play Binary 14, then P to claim victory and open the portal to Igneus.

Press V near Igneus for the fourth lesson. Press Enter, then 2 to
select MOV. Click one of your cards to copy its value, then click
a different card to replace its value. The gold numbers are keyboard
shortcuts. Escape backs up one selection. To win, press 1 to copy
your zero and 4 to replace the opposing 15. Press P to claim the
2–1 victory. The right portal opens and the objective changes to
defeating Sarude. Press V at the portal to return to the entrance.

Outside a match, R returns from any challenge room to Sarude.
The moon door leads back to the guild stairs. All four lessons use
fixed deals. You can challenge Sarude with V after his introduction
or finish all four lessons first for extra dialogue and match guidance.

In Sarude's match, click a card or press 1–8 to replace it. You can
replace three cards at the start and one in later rounds. Press Space
to keep the hand. Use the arrows to browse a long hand and Enter to
select a card. Play up to two cards per turn. For MOV or ADD, choose
one of your cards on the field and then a different target on either
side. MOV copies the value. ADD wraps at 16. Escape cancels a selection
or leaves the match. Press P to pass for the rest of the round and
Space to advance between rounds. Win two rounds to win the match.

Run `omega run --tests Source/squally/build.omg` to exercise the deck engine
in `squally/src/duel.omg`, board controls and quest progression.

After the orc fight, saves use SQP3. They preserve the dummy and orc
victories, the checkpoint in each forest zone and the current map,
including the guild and gauntlet rooms. Beating Alder upgrades the slot
to SQP4, which records four Hexus victories and distinguishes the four
challenge rooms. SQP5 records your first loss or draw against Sarude and quest
completion after a win or two losses or draws.

After completing Sarude's quest, hold I to view the prison key and MOV
card. Return to the guild hall and walk right past the stairs. Press V
to present the key at the prison door. This autosaves the unlock in SQP6.
Press V again to enter. On the first visit, Merlin approaches and warns
Squally about the troll. Movement resumes a second into the warning.
Wait for Merlin to leave, then use the door at the left end of the prison
to return to the hall. SQP6 autosaves when Merlin speaks. Restarting
before the warning replays the sequence. Restarting after it leaves the
exit open. SQP1 through SQP5 remain readable. Completed SQP5 saves
receive both rewards when loaded.

Walk right to fight the prison troll. Press Tab, type ADD and press
Enter to change Fortitude from subtracting three damage to adding three.
The purple bar counts down its 16 seconds. The editor pauses the timer.
Press Space on each turn. At 20 HP or below the troll uses its flask.
Press Tab, type DEC and press Enter to reverse its remaining pulses.
The flask uses up the troll's turn. Defeat returns you to the prison
entrance. Victory autosaves after the death animation and the troll
stays gone on later visits.

Continue right to Guano's cell. Press Space or Enter through the
conversation. Hold near the gate and press Tab. Use 0–9 to change the
multiplier and compare the four products with their targets. Escape
cancels the edit. Enter runs the new operation. Each rune takes 1.5
seconds to check. Four green runes raise the gate over five seconds.
Advance the remaining dialogue to recruit Guano. He follows Squally
between maps, alongside Scrappy. SQP6 autosaves the explanation and
recruitment. Leaving before recruitment resets the gate puzzle.

Return through the guild to the forest and head east to Lycan at the
town gate. Press V to talk. With Guano in the party, hold Shift and
click Lycan to send Guano over. He brings back the Town Key, one
alchemy ingredient and one smithing material. Hold I to check the
rewards. SQP7 saves the pair when Guano reaches Lycan. Each profile
can collect it once. Earlier SQP1 through SQP6 saves remain readable.

With the Town Key, stand at the wooden door east of Lycan and press V
to enter Elbridge. Press V inside the gate to return. Both crossings
autosave. Walk east to hear Scrappy suggest borrowing a boat. Press
Space or Enter to continue. The objective changes to “Find a ship.”
The game saves the event when the dialogue opens, so reloading skips
the conversation. Older profiles already past the trigger, inside the
house or with the town stone activated resume with the new objective.

Walk right to activate the life stone and press R to recall the party.
SQP8 keeps the guard roll, visit and checkpoint in 18 bytes. SQP8 and
SQP9 store the arrival event in bit 7 of byte 12 (zero-based), alongside
the existing Hexus progress.
Walk east past the stone to drop through the wind shaft onto the road
by Gramps’s house. Press V at the shack to enter, then walk right and
press V near Gramps. Space or Enter dismisses his warning. You can
talk to him again. Press V at the wooden door to return to the road.
Both crossings autosave. SQP9 uses the same 18 bytes as SQP8 and
identifies saves inside the house. Leaving restores the SQP8 town
location and preserves the life stone.

Press V between the western lanterns to cross to the rear street near
Mara. The lower crossing is between the downdraft and Gramps’s shack.
Cross there and let the updraft carry you above the ledge, then steer
left or right. Press R on any street to recall the party to the
activated stone. The front road ends at the first rise.

Each street has its own scene and collision data. The packer matches
the bridge endpoints by their Tiled names. SQPA stores the rear street
position in local coordinates with the same event fields as SQP8.
Crossing back restores the front street’s coordinates.

At the eastern lanterns past Liana’s door, press V to cross to the upper
street. The Bard stands to the left of the crossing. Press V near him
or Mara to ask about the docks. Finish the exchange with Space or Enter
to change the objective to visiting the Queen. After the audience, Mara
has a new line about Elriel and the Bard stops offering directions.

Press V at the wooden door on the rear street’s east ledge to enter
Liana’s hall. Use the same door to return. SQPB preserves the town
events and records your position on the landing. The camera centers
rooms narrower than the viewport.

Press V at the foot of the stairs to enter the palace. Walk right and
press V near Queen Liana. Space or Enter advances the conversation.
Finishing it autosaves the new objective to find Elriel. Speaking to
her again repeats her directions. The western door leads back to the hall.

After the rescue, Elriel appears beside Liana. Press V near Liana and
advance with Space or Enter. When she thanks you, she gives you either
a Bucket Helm or an Old Shoe. The game saves the item immediately.
Guano’s next line shows which one you received. After Liana answers,
Marcel enters to warn the party. If you quit after receiving the hat,
the palace resumes at Marcel’s first line. Advance through his last
line to receive the Wind Spellbook and the objective to head north.
Returning to Liana afterward repeats her shopping reminder.

Once you have the book, press G on a map with wind columns. Left and
Right adjust the horizontal speed. Up and Down adjust the vertical
speed. Each axis accepts −1, 0 or 1. Press 0 to stop both axes, Enter
to apply the values for 12 seconds or Escape to cancel. The editor
starts with the original downward example. Reopening it during an
edit shows the active values. The override affects the current map’s
columns and clears when the map reloads. The game keeps the spellbook
in your save. The two displayed instructions control the simulation
through these fixed values.

In Elbridge, stand in the west downdraft at the foot of the cliff.
Press G, 0, Up and Enter. Ride the reversed wind to the top, then move
left onto the street by the smithy. Follow it west to the north gate.
Press V at the gate to enter the Fields of Strife. Walk right to leave
the Fields and return to the upper street. Both crossings autosave.

To reach the first life stone in the Fields, walk left until the wind
pushes you back. Press G, 0 and Enter to stop both axes for 12 seconds.
Keep moving left through the tunnel and down the slope. Pass through
the stone to activate it, then press R to recall the party to it.
The horizontal and diagonal currents resume when the edit expires.

West of the stone, stand in the next downdraft and use G, 0, Up and
Enter to ride it above the ledge. Move left at the top to reach the
two Orc Swordsmen. Each has 18 HP and 8 MP. Their first available
cast spends 5 MP on Hot Potato. After a quarter second it drains 1 HP,
then repeats once a second for six pulses total. Press Tab, type INC
and press Enter to heal instead. Dealing damage transfers the effect
with a fresh timer and resets the edit. Purple marks under each health
bar show the remaining pulses.

Left and Right select an opponent. Space punches and F spends 5 MP
on Pound. Double Slash hits Squally and then Guano 100 ms later.
The patrol awards 48 base XP plus a level adjustment. Its IOUs and
materials are saved once, and the patrol stays defeated on return.

Continue west past the patrol and press V at the wooden door to enter
the cavern. Press V at the same doorway inside to return to the Fields.
Both crossings autosave. Follow the lower tunnel east to the cart lift.
Stand under the cart and jump as it nears the bottom on its way down.
Ride it up and jump right near the top to reach the upper walkway.
A restart on the walkway keeps the party upstairs. A restart on the
moving cart puts the party on the lower path below it.

Press V beside a colored torch to switch it on or off. Each gate sinks
when both torches above it are lit. Press V at the locked glass case
and Enter to inspect its card. Space or Enter advances the clue, and
Escape cancels inspection.

Leave red on, light blue and purple, and extinguish green. The case
unlocks after one second. Press V to collect the AND card. Hold I and
press Right to check the reward. The case stays unlocked if the lights
change again.

Relight green, walk left off the walkway and return east below it.
Jump from the blue gate to clear the dip at the green gate. At the far
wooden door, press V to reach the rear path of the Fields. Walk right
uphill to the wooden bridge. Press V to cross to the upper road, then
walk east to activate the second life stone. Cross back and press R
to recall the party to its active stone on the front layer.

Head east past the upper stone to trigger Scrappy’s warning. Press
Space or Enter, then run west to the wooden bridge. Press V to cross
to the rear path and hide behind the boulder to the right. Perceptron
speeds up after four seconds. Stay hidden until Scrappy speaks again,
then finish both pages to save the escape. Getting caught sends you
back to your active life stone after Perceptron speaks. Leaving during
an attempt also resets the chase on reload.

Continue east on the upper road to reach the lake in Zone 3-2.
Hold W as you swim toward the island to climb onto the grass.
Two Orc Bombers guard the middle of the island. Each has 21 HP
and 22 MP. They take turns and can cast Time Bomb on Squally and
Guano separately. Each countdown starts at seven and ticks once a
second. Press Tab, type INC and press Enter to reverse a countdown
for 3.1 seconds. The editor pauses combat and selects Squally’s
editable countdown first. A second edit can protect Guano.
Defeating both guards awards a single forest drop and saves the win.
Hold S to dive beneath it and press V beside the chest on the lake
bed. It draws from the generic forest pool. Press V at the hut on the
east bank to visit Matu. Shift-click Matu to send Guano to pick his
pocket, or press V beside him to play Hexus. The cage by the door is
breakable. Press V at the door to return to the bank near the life
stone. Return west through the lake entrance to reach the upper road
again.

Walk east from the lake to reach Zone 3-3. The camera pulls back as
you approach the shield. Sarude and Scrappy exchange four lines.
Press Enter or Space to advance. The last line sets the ambush
objective. Press V near Sarude to hear his final hint again.

To reach the life stone, stand just west of the overhang. Press B,
1 and Enter, hold W for a second, then move right above the lip.
The underside blocks a direct ascent from beneath the shield.
Press R to recall to the stone after activating it.
Continue east on either path to reach the wind tunnels in Zone 3-4.
The upper exit leads to the grassy ledge and the lower exit to the
passage under it. Walk back west on either level to return to the
corresponding path in Zone 3-3. The first updraft starts at the lip
of the ledge. Press G to change wind speed as in the wind hall.

Follow the lower passage east to the life stone. R recalls you to
the tunnel floor. Farther east, the floor drops into a flooded shaft.
Hold S in the gap between banks to dive into Zone 3-5. Swim down
to the chest and press V to claim one Ram Wheel. The second rewards
page shows the item after the notice fades. Hold W in the opening
between the two ceiling ledges to swim back to the shaft.

To reach Zone 3-6, start at the tunnel life stone. Move right into
the gap between the overhangs and hold W to jump into the updraft.
Let the next column lift you above the west floor. Move left across
the room and ride the far western column to the top. Walk east along
the ledge to find another chest with a Ram Wheel. Walk off the right
edge and hold S to return to the eastern shaft in Zone 3-4.

The grotto enemies, spike hazards, quest machinery, Gorgon encounter,
army, mage portal and exit to Zone 3-7 are still pending.

The Wind Spellbook also unlocks quick warp. Click the tornado below
the potion icon or press T. Click Warp or press Enter to confirm.
Escape or Cancel keeps you on the current map. From outside the guild
you arrive in the warp shrine. Press V beside Fraya to ask about the
shrine. The western gate connects to the guild hall. From any guild
map, quick warp returns you to the previous map at its default spawn.
If there is no saved return map, you arrive in Elbridge.

Press V at the next crossing east of the Bard to reach the uphill road.
Chiron stops you at the gate until you speak with Queen Liana. Space
or Enter dismisses his warning. After the audience, walk right through
the lanterns into Sullen Forest. Walk left to return. Crossing either way
autosaves at the destination spawn. On the slope, R recalls the party
to the activated town stone. In the forest, walk past the first life
stone to activate it and use R to recall the party there.

Walk off the first ledge to enter the flooded cavern. Hold S or Down to
dive under the overhang. Hold W or Up to surface and steer left to
jump back onto the bank. Use Tab to set the ceiling blades to 90 and
the flails to 270 before swimming east. The passage opens into a second
shaft beyond the traps. Swim along the bottom or punch toward the IOU
to pick it up. Hold I to see the balance. The pickup autosaves and
can only be collected once per profile.

Swim straight up the eastern shaft until you clear the tunnel roof.
Keep holding Up and steer left to land on the low end of the island.
Climb the slope to activate the second life stone. Continue left to
the island chest and press V beside it. R recalls the party to the last
stone touched, including from the rear path. Walk off either end to
drop back into the water.

Press V at the wooden bridge between the island chest and life stone to
cross to the high trail. Approaching the Ogre starts a fight with the
Ogre (20 HP) and an Orc Grunt (11 HP). Use the left and right arrows
to pick a target and Space to punch. The Grunt starts selected.

The dummy and first Orc award 16 XP each. The prison Troll awards 25,
bringing Squally past the 48 XP needed for level 2. This refills HP and
MP and unlocks Pound. In the high trail fight, press F to spend 5 MP on
a 1.5× unarmed roll. Both attacks add the level 2 damage bonus after
rounding down. Winning adds 34 XP for a total of 43 / 112 toward level 3.
The game derives XP from one-time victories, including those in older saves.

Punch the Grunt first. When it throws its flask, press Tab, type DEC
and press Enter to drain its remaining health. Once the flask finishes, press
Tab, type SUB and press Enter to turn the Ogre’s +3 Strength bonus into
a penalty. Strength lasts 12 seconds and the Ogre can cast it again.
The editor pauses the timer. Surviving enemies take turns responding
to punches. Victory autosaves. Quitting mid-fight restarts the encounter
on Continue.

On your turn in either Sullen Forest fight, press P or click the flask below
the MP bar to throw a potion to Squally. You can do this before reaching
the Quick Potion totem. The fight pauses while you choose. Confirming
spends one potion and one turn. Squally winds up for 0.2 seconds, then
the bottle arcs overhead and restores 10 HP or 3 MP on landing. Enemies
respond when the 1.5-second recovery ends. The game saves the inventory
change even if you quit before the fight ends.

The Ogre awards 2–4 IOUs and draws once or twice from each of the
tier-one alchemy and smithing pools. A draw can miss. Each pool removes
successful picks, so this encounter can award up to four distinct
materials. The Grunt has no separate drop pool. Hold I to review the
payout, both chests and the total IOU balance.

Walk east past the potion totem and press V at
the lever by the far wall. Once the three sections rise, walk left to
Bridge C and press V to cross to the eastern bank. Press V there to
return, walk off the bank to the left to drop into the shaft, or press R
to recall to the last forest stone. The lever and crossings autosave.

Walk right from Bridge C to face the Orc Warrior (23 HP) and Troll
(38 HP). The Troll starts selected. Press Left to target the Warrior
when approaching from the bridge. Each enemy uses a separate healing
flask. Edit each with DEC. The Warrior can throw once before running
out of mana for another throw. Use ADD to reverse the Troll’s Fortitude
for the rest of its 16-second duration. The Troll can renew it.

Bring health potions from the rear and island chests. Save Pound for
the Troll while Fortitude is reversed. Winning grants 44 XP, 2–4 IOUs
and an independent roll from the same material pools as the Ogre.

Follow the slope east until you reach a rock face. Hold D and tap W
to jump onto the grassy ledge. A horse paces here between the map’s
two NPC barriers. Keep walking right across the narrow gap to collect
the second IOU. Hold I to see the wallet total. To return, jump left
at the step between the ledges, or press R to recall to the last stone.

Past the IOU, drop into the water and hold S and D to dive under the
rock and cross into Zone 2-1. Continue right to climb the first ridge.
Hold S and A to swim back, then W and A to surface at the IOU ledge.
Follow the road past the Hexus card totem. Press V beside Chiron to
hear what happened to Elriel and Space or Enter to close the dialogue.
Press V again to challenge him to Hexus. Use the same controls as at
Sarude’s table. Chiron plays a 23-card deck with MOV and ADD. The first
win earns three or four IOUs and a chance at a tier-one card. After
a completed match, V opens a rematch directly.
With Guano in the party, Shift-click Chiron on the temple road to send
Guano over. He brings back one or two distinct tier-one materials from
the combined alchemy and smithing pool. The game saves when Guano reaches
Chiron. Hold I to see the items again. This works once per profile.
The life stone east of Chiron becomes the local R recall point. Before
activating it, R recalls the party to the last active Zone 2-0 stone.
Press V on the wooden bridge just east of Chiron to cross to the lower
temple passage. Walk right under the torches for an IOU. Return over
the same bridge or press R to recall to the active stone.

Punch the tan vase by the east wall with Space. The forest pool shuffles
a 50% mana orb roll and a 35% IOU roll and awards the first success.
A miss increases the next attempt’s chances. Touch or punch the drop
to collect it. Mana orbs restore 30% of maximum MP, rounded up.
The broken vase follows its own arc while the reward stays near the
break point. Its 113 × 92 collision box lands on terrain and platforms.
You can push it like a cage piece. Debris does not yet collide with
other debris.
The two PNGs in `Resources/Public/Particles/Objects` used for this
effect are the embedded textures from ManaOrb.plist and VaseBreak.plist.
Crossing the temple bridge preserves HP and MP.

Press V at the jigsaw shrine between the IOU and the vase. The Orc Grunt
has passed with 20 points. Press 2 to stage ADD, then choose a source
from your row (1–3) and a different target (1–6). You can also click
the card and targets. Card values wrap at 16. Press P to finish or Esc
to back up one selection. Enter retries a loss.

Continue east past the life stone on the main road to enter Zone 2-2.
An ogre and a troll guard the waterfall bank. Use Left or Right to
select the enemy on that side. Press Tab on the ogre and enter SUB to
reverse Strength for the rest of its 12 seconds. Select the troll and
enter ADD to reverse Fortitude for the rest of its 16 seconds. The
clocks pause while editing. Each enemy can recast its own effect.
The troll carries one healing flask. During the cast, press Tab and
enter DEC to drain up to 8 HP.

The pair awards 47 XP, including the level 3 map’s catch-up bonus.
Clearing the trail, east bank and waterfall brings the total to 182 XP. At 160
XP Squally reaches level 3, refills to 20 HP and 10 MP, and gains a
second point of bonus damage on punches and Pound.

Follow the bank down into the water and hold S to dive into the shaft.
Hold W and A to swim back up the bank. Walk west to return to Zone 2-1
or press R to recall to the last active stone. Walking through the edge
portal preserves HP and MP in both directions. Saves use room 9 for
the waterfall bank.

Keep diving at the bottom of the shaft to enter Merlin’s sanctum in
Zone 2-3. Walk right and press V to speak to Merlin. Advance all four
lines with Space or Enter to receive the Water Spellbook. Talking to
Merlin again repeats his last hint.

Press B to edit the swim hack. Set the return value to 1 and press
Enter, then immediately hold W under the middle of the arch to return
to the waterfall. Esc cancels the edit. The spell works outside combat
across the forest. Each cast grants one second of swimming in air,
followed by a two-second cooldown. Use A and D to steer and S to dive.

Back on the west side of Zone 2-2, stand below the high grassy ledge.
Run the swim hack and hold W immediately to rise through the platform.
Face the caged cow and press Space to break the cage. The rescue saves
automatically. On later visits you can still break the empty cage.

Press V at the shrine just left of the cow. The Troll has passed with
29 points to your 15. Press 2 to stage ADD, then pick one of your four
cards and a different target on either side. Both players lose their
last life on a draw. Press Enter to retry. You can replay either shrine
after a win, but each awards its own prize only once.

The Water Spellbook also opens a route above the flooded tunnel.
Return to the second IOU ledge east of the horse in Zone 2-0. Stand
near its right edge, press B, 1 and Enter, then hold W for a second.
Steer right onto the rising ridge and keep going into Zone 2-1.
Walk left to return or drop off the eastern end toward the lower road.
Both crossings preserve HP and MP and save at the destination spawn.

Press V beside the metal chest on the upper shelf to collect two Copper
and sometimes one Quartz. Hold I to review the haul.

Inside the temple, head left from the wooden bridge to the low end of
the stairs. Cast the swim hack and hold W to rise through the stone.
Jump right with W and D and press V beside the chest on the second
step. Hold I to see its remaining materials and potions. Walk off the
left edge to drop back into the passage.

Two mounted goblins guard the top step. Choose a target with Left or
Right. Each rider has 17 HP and enough mana to cast Siphon Life once.
During the spell, press Tab, type DEC and press Enter. Each remaining
pulse drains one HP from the caster and heals Squally. Each cast has
seven pulses, half a second apart. After casting, the riders counter
with slashes for 3–5 damage. The pair awards 40 XP at level 3 or 50
at level 2, plus materials and IOUs. Press V at the west end of the upper
stairs to visit the sky dock. Walk left to return to the stairs.
The distant ship is visible before travel unlocks. The skull door at
the far right opens after Elriel’s rescue. Press V under the ship to fly to Elbridge.
Press V by Dudly to ask about boarding, then Enter to ask or 2 to leave.
You can board without talking to him. At the Elbridge dock, walk left
to the palace or press V at the ship to fly back. Before the rescue,
Dudly turns you away in Elbridge and the ship stays offshore at the temple.

At the east end of the upper stairs, press Tab by the yellow stone door.
Use 0–9 to change the addend in `add zcx, 2`. The editor previews the
result for inputs 0 through 3. Enter runs the four rune checks over
12 seconds. Tab or Esc cancels the draft. Matching all four targets
opens the door and autosaves the unlock. Once the door finishes lifting,
press V in the opening to enter the wind hall (Zone_2_4).

Walk right past the lower life stone and cross the first vent without
stopping. Step on the stone button on the lower floor to slide the
trapdoor open. The button stays down after you leave or reload.
There are three loose IOUs in the hall. Look just east of the switch,
on the eastern ledge and at the west end of the upper gallery. Walking
back toward the switch after landing picks up the first one.

The first vent passes between three pairs of spiked logs. Press Tab near
the shaft and use Left or Right to select one log. Press 0–9 to set its
frame, N to hold it, D to reverse or I to restore normal rotation. Enter
applies the edit for 16 seconds. Esc cancels it. Frames 0, 4, 5 and 6
retract the spikes. Contact follows the frame before the increment.

Return to the first vent, ride it up and step right onto the middle
landing. The second vent lifts you to the eastern ledge. Jump right
into the third vent and stay on its right side to clear the hatch.
Move left onto the upper gallery to activate its life stone. Press R
to recall to the last stone activated in this hall. Jump across the
gap to the west and up the stairs to reach the upper door.

Face east just past the upper stone and press Space to smash two vases
with one punch. The hall has eight breakable vases. Five more sit in
the background. Vases reset on reentry, but each collected drop stays
claimed for that profile.

Just west of the upper stone, press V at the Orc Warrior shrine to start
the third Endian Forest Hexus puzzle. Press 2 to select MOV, then 1 or 2
for the source and 1–8 for the target. You can also click the cards.
Each Absorb on the opponent’s hex row blocks one MOV against that row.
Press P to pass. Enter retries a loss or returns you to the gallery after
a win. Only the first win awards a prize.

The left edge of the lower hall returns you to the upper temple stairs.
Press V at the upper door to enter the shaman chamber. Press V under
the down arrow to return to the gallery. Both crossings preserve HP
and MP. The clay and gray vases on the lower floor use the same drop
pool as the wind hall.

Walk east to fight the two Goblin Shamans. Each has 17 HP and 37 MP.
Choose a target with Left or Right. Press Space to punch or F to use
Pound. The shamans take turns responding. Curse of Tongues costs 6 MP
and stops Squally’s turn for six seconds. Press Tab, type NOP and press
Enter to skip the speed penalty for the rest of that cast. The timer
pauses while the editor is open.

While the curse is still active, including after an edit, the shamans
can spend 9 MP on Shadow Bolt. After the cast, a ring flashes and the
bolt arcs toward Squally. It deals 4–6 damage on contact. The rear
shaman's shots take longer to arrive. Let the curse expire
before attacking again to encourage another curse instead. A shaman
without enough mana can slash for 3–5 damage. Victory awards 75 XP
at level 2 or 60 at level 3, plus a single forest loot roll.

Temple doors have a 192-unit interaction area centered on the opening.
The top of each frame is a one-way ledge. Jump through it from below
or land on it from above, even when the door is locked.

After the fight press V at the up-arrow door to enter the lower
landing in Zone 2-6. V at the landing door returns to the shaman
chamber. HP and MP carry across both ways. The empty cage between the
chamber doors breaks on a punch and resets on reentry. Both warps to
the chest ledge have the disabled-portal component in the source map.

Walk right from the landing door to activate the life stone. Press R
to recall to it. There is one vase west of the door and another below
the stairs. Jump up the six treads and leap onto the terrace.

The Goblin Grunt Boar (16 HP) and Orc Warrior (23 HP) guard the
terrace. The rider spends 8 MP on Haste after the first hit. Press
Tab, type NOP and press Enter to skip the +2 speed bonus for the
rest of its six seconds. Each fighter can use one flask. During a
flask cast use Tab, DEC and Enter to reverse its eight healing pulses.
The warrior can also spend 4 MP to throw an axe. Victory awards one
forest loot roll and 68 XP at level 2 or 55 XP at level 3.

Continue east to the wooden bridge. Press V to cross to the rear
stairs or return to the terrace. Jump up the stairs to the west.
Ride the updraft to reach the green vase. R recalls the party to the
landing life stone if it has been activated.

Continue west past the green vase to the second bridge. Press V to
cross to the gallery. Two tan vases and the vent are west of the
bridge. Jump east across the gap and climb six steps to the long
shelf. There are two IOUs and two gray vases along the way. Press V
beside the chest at the east end to open it.

Press V beside Lycan on the gallery and advance with Space or Enter.
Finishing his first conversation awards one wooden sword, axe, club
or wand. With Guano in the party, Shift-click Lycan for a separate
roll of one or two crafting materials. Hold I and press Right to see
both rewards.

After receiving the gift, press H beside Lycan to play Hexus.
V still starts a conversation. His 33-card deck includes all three
zeroes, MOV, ADD, SHL and SHR. A shift affects every card in one
row. SHL doubles each value and discards the high bit on overflow.
SHR halves each value and rounds down. The first win awards three or four
IOUs and a chance at a Tier 1 card. Rematches update the record
without awarding another prize.

Matu in the lake hut plays Tier 5 Hexus. His 36-card deck includes
two zeroes of each suit, MOV, ADD, SHL and SHR. The original generator
requests 62 attack. The available number cards total only 54, so the
original search returns nine threes, nine twos and eight ones. Matu
awards his own first-win prize from the same forest pool as Lycan.

Jump into the vent west of Lycan. Ride the three wind columns until
you clear the sloped landing, then move right. Run up the ramp and
jump east across the gap. Climb the six steps and jump onto the
shelf with the second life stone. R recalls you to the last stone
activated in this room, including from the rear stairs. There is a
brown vase east of the skull door.

Press V at the summit shrine to start Hexus puzzle D. Space closes
the overflow lesson. Click a Shift Left card or press 2, then click
a row or press 1–6 from top to bottom. Esc cancels the selection.
Each card in the chosen row doubles and keeps its low four bits.
Press P to pass. The first win awards a card and IOUs.

Press V at the skull door to enter King Grogg’s throne room in Zone 2-7.
The west door returns to the summit. Jump up the steps to the throne
to start Grogg’s four lines of dialogue. Space or Enter advances a line.
The last line saves the conversation and starts Grogg’s dragon attack.
The fireball launches after 0.2 seconds and can hit Squally or Guano.
An overworld hit signals the encounter without deducting health.
Reloading skips the completed speech and opening animation.

A hit or the force-combat trigger initializes the party once. The packer
pairs Grogg and his two group-a shamans from Zone_2_7 with the five
spawn markers in Combat_TempleBoss by team and spawn order. Regenerate
the forest pack before running a build that expects these records.

Four black triangles close over the throne room in half a second.
At one second the camera switches to the temple battlefield. Squally,
Guano, Grogg and the two shamans animate on their own platforms.
Each card shows health in green, mana in blue and turn progress in
gold. At the white mark (75%), time pauses for a party member to choose
an attack. Press 1 for Grogg or 2 or 3 for a shaman. The red underline
marks the target. Space or Enter selects Squally’s punch or Guano’s axe
slash. Squally can press Q to spend 5 MP on Pound instead.

Staged attacks turn orange and fire at the end of the bar. A hit during
that window interrupts the attack and halves progress. A purple bar
means Curse of Tongues is slowing that fighter. The camera follows the
caster and target as Dragon Breath and Shadow Bolt cross the platforms.

Scrappy pauses the first combat fireball after a quarter second. Press
Space or Enter to continue, then Tab while the shot is airborne. Opening
the editor early skips the warning. Press C to copy Stop fireball, or
type 0 to stop it, -1 to reverse it toward Grogg, or 1 to resume normal
flight. Enter applies the multiplier for up to three seconds. Tab or
Escape cancels the edit. A reflected shot can damage Grogg.

When a purple bar appears, press Tab, type NOP and press Enter to
bypass that fighter’s curse. Repeat for the other fighter if needed.
A fireball in flight takes priority over curse edits.

Outside the editor, Escape saves the overworld position and returns to
the menu. Defeating Grogg autosaves the result. Press Space or Enter
to return to the throne room. The party earns 140 XP at level three
or 175 XP at level two. Reaching 400 XP raises Squally to level four
and refills his 22 HP and 11 MP. The reward includes one Copper, two
Wood, one Honey, one Feather, 2–4 IOUs and up to one potion.

After defeating Grogg, head right to the tall cage. Face it and press
Space to punch through the bars. Use Space or Enter to advance the
conversation. Finishing the fourth line autosaves the rescue and
Elriel walks to the east exit. The objective changes to returning to
the queen in Elbridge. If you leave before finishing, you
can break the cage again on your next visit.

The east skull door starts rising when the cage breaks. After the
conversation, press V by the door to reach the sky dock in Zone 2-8.
Press V again at the dock’s skull door to return to the throne room.
Both crossings autosave and preserve health and mana.

Grogg’s flask, the chamber chest, wind hall enemies and treasure
passage are pending.

Walking into the potion totem unlocks Quick Potion for this profile.
Click the flask in the upper left or press P outside combat. The game
pauses while you choose. Click a row or use Up/Down and Enter to drink.
Escape or P closes the panel. Health potions restore 10 HP and mana
potions restore 3 MP, capped at 18 HP and 9 MP at level 2 or 20 HP and
10 MP at level 3. A full stat leaves the
potion in the bag.

Each use autosaves and consumes one copy from the rear chest first,
then the island, temple, gallery and lake chests in order. Hold I and press
Right to inspect the remaining contents of all opened chests. Press
Left to return to the rewards view. Empty chests stay open.

Saves retain horizontal position and distinguish the island from the
tunnel below it. Reloading underwater places Squally on the cavern floor.

Press V near the first ledge to cross to the rear path. Walk left up
the slope and press V beside the rear path chest. Hold I to review the
contents of both chests side by side. Each chest draws three to five
times from a combined tier-one pool of
alchemy materials, smithing materials and potions. Each draw tries items
in shuffled order until one succeeds or all fail. The same chest cannot
award an item twice. Both chests can grant the same material, and the
bag keeps both copies. Return at the crossing or press R to recall the
party to the activated forest stone.

SQPC extends the town record to 20 bytes in the palace, on the upper
street, on the hill or after receiving directions or finishing the audience.
Byte 18 stores the room in the low four bits (1 for the upper street,
2 for the slope, 3 for Sullen Forest, 4 for its rear path, 5 for the island,
6 for the high trail, 7 for the temple road, 8 for the temple passage,
9 for the waterfall bank, 10 for Merlin’s sanctum, 11–15 for town).
Room zero with the town flag (byte 16, bit 7) selects SkyDock_1 in
SQPC and later saves. With the flag clear, zero still means outside town.
The older SQP8 format has no room byte and still loads the town entrance.
Bit 5 records directions until the
audience replaces it with bit 4. Bits 6–7 store the forest checkpoint
(0 for none, 1 for the first stone, 2 for the island). Byte 19 is the complement.

Opening only the rear path chest saves a 24-byte SQPD record. Bytes 20–21 store
the twelve item flags and an opened flag in bit 12. Bytes 22–23 store
their complements. Loading restores the chest and its rewards without
rerolling them.

Collecting the cavern IOU before opening the island chest uses 26-byte SQPE. The
chest mask can be zero until the chest opens. Byte 24 holds the pickup
flag and byte 25 its complement. The wallet adds this pickup to any high trail
payout each time it reconstructs the balance.

Opening the island chest autosaves a 30-byte SQPF record. Bytes 26–27
store its item and opened flags. Bytes 28–29 store their complements.
This format preserves both chest rolls independently and allows the
earlier chest and IOU fields to be empty.

Raising Bridge C before defeating the Ogre writes a 30-byte SQPG record. Bit 1 of byte 24
keeps both ends open and bit 0 still records the IOU. Both chest fields
are optional. Older profiles start with the bridge lowered.

Older SQPH profiles store victory in bit 2 of byte 24. They keep the
encounter cleared and retain their original inventory. New victories
write 34-byte SQPI records when Quick Potion is locked and MP is full.
Bytes 30–31 store the ten material flags in
bits 0–9 and the IOU award in bits 10–12. Bytes 32–33 store their
complements. Both the bridge and victory flags survive either order of
completion. Loading restores the exact payout without another roll.

After spending mana or unlocking Quick Potion, profiles use 38-byte SQPK.
Byte 34 stores HP in its low seven bits and the unlock in its high bit.
Byte 35 stores MP and bytes 36–37 hold the complements. SQPJ still
loads with its recorded HP and MP and the menu unlocked. The chest
flags track remaining potions. A zero trail payout is valid before the
fight or after a legacy victory. Older profiles unlock the menu on
contact with the totem. Life stones, respawning and changing maps
restore both stats. Continuing an interrupted battle resets both stats.

The first east bank victory upgrades the profile to 42-byte SQPL.
It preserves the SQPK fields and adds the Warrior’s payout in bytes
38–39 and their complements in bytes 40–41. A valid payout marks the
encounter cleared. Hold I to see both encounters’ rewards.

Picking up the ledge IOU writes SQPM with the same 42-byte layout.
Bit 3 of byte 24 records this pickup separately from the cavern IOU.
The bank payout can be zero if Squally reached the ledge without a fight.
Earlier profiles retain their rewards and can collect the new IOU once.

The temple stone writes SQPN. Bit 4 of byte 24 records its activation
independently of both Zone 2-0 checkpoints. SQPN retains the 42-byte
layout and allows an uncollected ledge IOU. The temple passage uses room
8. Collecting its IOU writes SQPO with bit 5 of byte 24 set independently
of the stone and the other two IOUs. Collecting a vase reward writes
SQPP. Byte 24 uses bit 6 for mana or bit 7 for an IOU. The loader rejects
records with both bits set. The vase reappears on a new visit, but a claimed reward
cannot be collected twice.

The first shrine win writes a 44-byte SQPQ record. Byte 42 stores
3 or 4 IOUs in the high three bits and the Tier 1 card index in the low
five bits. Zero means the card roll missed. Byte 43 is its complement.
The completed shrine allows replays without another award.

Winning the waterfall battle writes a 48-byte SQPR record. Bytes
44–45 hold the little-endian drop roll and bytes 46–47 its complement.
Byte 42 can be zero if the shrine is still unsolved. Any three of the four
earlier forest party victories give Squally enough XP for level 3, as does
beating the shamans and one earlier party.
Loading an earlier record leaves the waterfall encounter available.

Room 10 identifies Merlin’s sanctum. The permanent Water Spellbook
unlock changes the 48-byte record tag to SQPS. Its waterfall loot
field can be zero if the party skipped the fight. The editor, active
swim time and cooldown reset on profile load.

Saving on the high ledge, opening its chest or rescuing the cow writes a 50-byte SQPT
record. Bit 0 of byte 48 marks the rescued cow, bit 1 selects the upper
platform in room 9, bit 2 preserves the Water Spellbook and bit 3 selects
the upper shelf in room 7 or the stairs in room 8. Bit 4 records two Copper and bit 5 records
two Copper plus one Quartz. Both bits clear means unopened, including
in older saves. Both set is invalid. Bit 6 selects the sky dock in room 8
and cannot be combined with either upper platform flag. Bit 7 records the
unlocked addition door. Byte 49 holds the complement. The platform
flags clear when Squally leaves the ledge. Without them, the same
horizontal position loads on the lower route. Room 5 covers the island
and the eastern ridge in Zone 2-0.

Solving the waterfall shrine writes SQPU. Byte 50 holds the second
Hexus reward and byte 51 its complement. Byte 42 still holds the temple
shrine reward and can be zero if that shrine is unsolved. Both card
handles and the sum of the IOUs are restored on load.

Chiron’s pocket writes SQPV. Byte 52 stores two four-bit material IDs.
The first is in the low four bits. An empty upper half means only one
item dropped. Byte 53 stores the complement. The two shrine rewards can
still be zero, and Lycan’s original pocket and key fields stay intact.

A finished match with Chiron writes SQPW (68 bytes), even if Guano
has never picked his pocket. Byte 54 holds the first-win prize. Bytes
55–60 store wins, losses and draws as little-endian 16-bit counters
that stop at 65535. Bytes 61–67 hold the complements of bytes 54–60.
Earlier profiles start with no matches played.

Opening the temple chest writes SQPX (72 bytes). Bytes 54–67 retain
Chiron’s record, with zero counters and prize if no match was played.
Bytes 68–69 store the remaining chest items and the opened flag in
the same format as the island chest. Bytes 70–71 hold their complements.
Older profiles start with the temple chest closed.

Defeating the goblin riders writes SQPY (76 bytes). The chest mask can
be zero if the chest was skipped. Bytes 72–73 store the forest drop
roll, and bytes 74–75 hold its complement. Reloading restores the
reward and keeps the upper floor clear.

Entering the wind hall or saving its switch or either stone writes SQPZ
(78 bytes). Byte 76 uses bits 0 and 3 for the lower and upper stones.
Only one can be active. Bit 1 marks the current hall, bit 2 selects a
raised floor, bit 4 selects the gallery above the middle floor and bit 5
remembers the stone button. Byte 77 holds the complement.
The hall uses room 10 with bit 1 set. Room 10 with neither bit 1 nor
bit 6 set still loads the spellbook chamber. The rider roll may be zero in SQPZ.

Collecting a wind hall IOU extends this record to SQH1 (80 bytes).
Byte 78 uses bits 0, 1 and 2 for the floor, ledge and gallery IOUs.
Byte 79 holds its complement. Earlier saves start with no hall IOUs.
Reloading reconstructs the wallet from claimed pickups and rewards.

Solving the Orc Warrior shrine writes SQH2 (82 bytes). Byte 80 uses the
same Tier 1 card and IOU encoding as the earlier shrines. Byte 81 holds
its complement. Byte 78 may be zero if no hall IOUs have been collected.

Collecting a wind hall vase drop writes SQH3 (86 bytes). Byte 80 can
be zero before the shrine is solved. Bytes 82 and 83 track collected
mana and IOUs respectively, with their complements in bytes 84 and 85.
Bits 0–7 correspond to map objects 982, 983, 986, 987, 988, 1016, 1017
and 1022. A vase can appear in only one mask. Earlier saves start with
both masks empty.

Entering the shaman chamber or retaining a drop from it writes SQH4
(88 bytes). Bit 6 of byte 76 selects the chamber in room 10, mutually
exclusive with the wind hall location bits. In byte 86 the low four bits
record mana and the high four record IOUs for objects 902, 903, 910 and
911 in that order. Byte 87 holds the complement. Returning without a
drop restores the shortest compatible record for existing progress.

Defeating both shamans writes SQH5 (92 bytes). Bytes 88–89 hold the
little-endian forest reward roll and bytes 90–91 its complement.
The roll restores the open door and the party’s materials and IOUs.
Earlier profiles start with the shamans undefeated.

SQH6 (94 bytes) adds the lower landing. Byte 92 stores the two vase
mana claims in bits 0–1, IOUs in bits 2–3, the life stone in bit 4,
the current room in bit 5 and the stair position in bit 6. Byte 93
is its complement. A return trip with no new claims or checkpoint
uses SQH5 again. A vase cannot grant both mana and an IOU.

SQH7 (98 bytes) retains the landing fields and stores the terrace
victory roll in bytes 94–95, little endian, with their complements
in bytes 96–97. Returning to earlier rooms keeps the same roll.

SQH8 (100 bytes) adds the rear stairs. Byte 98 stores a mana claim
in bit 0 or an IOU in bit 1 and the rear position in bit 2. Byte 99
is its complement. Returning without a claim uses the earlier format.

SQH9 (108 bytes) stores both gallery IOUs in bits 0–1 of byte 100
and the gallery position in bit 2. The position requires both the
landing and raised floor flags in byte 92. Byte 101 holds four mana
bits and four IOU bits for the gallery vases. Bytes 102–103 are the
complements. Bytes 104–105 hold the gallery chest mask in little-endian
order and bytes 106–107 hold its complements. Earlier formats still
load and remain in use until a gallery field is needed.

SQHA (112 bytes) adds Lycan’s gift in byte 108 (1–4 in the order
listed above) and his pickpocket roll in byte 109 using the same
material IDs as Chiron. Zero means unclaimed. Bytes 110–111 hold
their complements. Earlier profiles default both fields to zero.

SQHB (126 bytes) adds Lycan’s Hexus record in bytes 112–125.
It uses the same layout as Chiron’s record in bytes 54–67, with
a separate prize and separate win, loss and draw counts. Profiles
through SQHA start with no matches against Lycan.

SQHC (128 bytes) adds a summit flag byte at 126 and its complement
at 127. Bits 0–1 track the brown vase (0 intact, 1 mana, 2 IOU).
Bit 2 puts the player on the summit and requires the raised floor
in Zone 2-6 with the gallery bit clear. Bit 3 selects the second
life stone instead of the landing stone. A profile can reach the
summit without playing Lycan. In that case his record stays empty.

SQHD (130 bytes) adds the summit puzzle reward at byte 128 and its
complement at 129. The reward persists even if the summit flags
clear. SQHE (132 bytes) also accepts an empty reward when the player
skipped the puzzle. Byte 130 holds mana drops in bits 0–1 and IOU
drops in bits 2–3 for the two throne room vases. Bit 4 marks the
current room as Zone 2-7 and bit 5 records Grogg’s completed speech.
Byte 131 is the complement of byte 130.

SQHF (134 bytes) records Grogg’s defeat after his speech. Byte 132
stores 2–4 IOUs in bits 0–2. Bit 3 marks a health potion and bit 4 a
mana potion. Drinking the potion clears its bit. The IOU count stays
in the record so reloading restores the guaranteed items and XP once.
Bits 5–6 of byte 132 store Liana’s reward (0 for none, 1 for Bucket
Helm, 2 for Old Shoe). A reward requires Elriel’s rescue. Bit 7 records
the Wind Spellbook and requires a hat. Earlier saves with the hat
but no spellbook resume Marcel’s warning. Byte 133 complements byte 132. In SQHF, bit 6 of byte 130 records
Elriel’s rescue. Existing SQHF records with this bit clear keep her
in the cage. Earlier formats start with Grogg alive.

SQHG (136 bytes) extends SQHF when a return map is saved or the player
is in the warp shrine or on the north street in Elbridge. Byte 134 stores the previous non-guild map in
bits 0–4. Zero selects the town fallback. Bit 5 marks the north street.
Bit 7 distinguishes the shrine
from the guild hall. Byte 135 complements byte 134. The spellbook is
required for this record.

SQHH (138 bytes) separates the quick warp return map from the location
flags when visiting the Fields, remembering a return to the Fields or
saving an active Fields stone. Byte 134 keeps the north street and shrine
bits. Bit 6 marks the front Fields layer, bit 4 the cavern and bit 3
the rear Fields layer. Bits 6 and 3 together mark the lake. Bits 4 and 3 mark the hut.
Bits 6 and 4 mark the siege approach. Bits 6, 4 and 3 mark the wind
tunnels. Bit 5 selects the upper road, cavern walkway, lake island,
ledge above the shield or upper tunnel route. The combination of bits
5 and 3 identifies the flooded chamber. Bits 5, 4 and 3 together
identify the grotto. Its upper ledge uses a separate flag in SQHO.
Bit 2 remembers a completed Perceptron encounter in SQHH and later.
The low two bits store the active Fields stone (0, 1 or 2). In SQHG,
the low five bits still belong to the return map. In SQHH and later,
the low seven bits of byte 136 store the return map ID and the high
bit remembers the lake life stone. Both bytes 134 and 136 are followed
by their complements.

SQHI (142 bytes) extends SQHH after the Fields patrol is defeated.
Bytes 138–139 store the little-endian generic drop roll and 140–141
store their complements. The roll also records the victory.

SQHJ (144 bytes) adds the torch state at byte 142 and its complement
at 143. Bits 0 through 3 record changes from the red, blue, green and
purple map defaults. Bit 4 remembers the solve event even during the
opening delay. Bit 5 marks the AND card collected. Existing saves use
the original torch defaults.

SQHK (148 bytes) stores the remaining lake chest contents as a little-endian
mask in bytes 144–145 and their complements in bytes 146–147. Bit 12
keeps the chest open after its last potion is used. Older profiles start
with the chest closed.

SQHL (150 bytes) adds Matu’s two material rolls in byte 148 and
their complement in byte 149. An unopened lake chest uses a zero
mask in this record. Visiting the hut alone keeps the shorter format.

SQHM (164 bytes) adds Matu’s Hexus record in bytes 150–163 using
the same layout as Lycan’s record. It corresponds to the original
`matu-hexus` key. Byte 148 stays zero if Guano has left Matu’s
pocket untouched. Older profiles start with no matches against Matu.

SQHN (168 bytes) adds the island guards’ reward in bytes 164–165
and its complement in bytes 166–167. The reward marks the encounter
cleared. The chest, Matu’s pocket and his Hexus record can all stay
empty. Swimming under the island leaves the encounter available.

SQHO (170 bytes) adds the mage briefing and the Zone 3-3 life stone
in bits 0 and 1 of byte 168. Bit 2 marks the Zone 3-4 stone.
Bits 3 and 4 record the Zone 3-5 and 3-6 chests and their guaranteed
Ram Wheels. Bit 5 selects the upper ledge while in Zone 3-6.
Byte 169 holds the complement. These flags are independent. The island reward may be zero in this format.

The lower wind tunnel, drops from the upper street, the seagull puzzle,
the rest of Sullen Forest,
other shrine destinations,
the palace’s other exits, foreground cells with
depth fading, deck editing, general inventory and other pickpocket
targets are pending.
Combat takes place at the encounter point. Enemy patrols and loot for earlier encounters are pending.

Omega interpolates part positions, scales and shortest-arc rotations
into a contiguous span of nodes. The title uses a mirrored, half-speed
Idle with a wooden wand. In the forest, Jump plays while rising. Idle or
Walk resumes on descent. SQAS adds Swim and SwimVertical to the four
SQA2 clips and shares their part order. SQAC adds AttackPunch for combat.
SQAT extends that rig with ThrowItem. The orc grunt, swordsman, troll, ogre, shaman and mounted
goblin use SQA3 to change draw order between clips while reusing part
textures. The importer resolves each SCML file ID within its folder
before assigning a shared texture index to the rider and mount.
The Warrior uses SQAB to keep AttackThrow and ThrowItem separate.
Guano’s SQA3 rig stores Idle, Walk, Attack and Death. Rebuild guano.sqa
and the forest maps together to load the combat clips and camera targets.
A rig shares 128 animation keys across its clips and supports up to
40 parts per key. Gorgon's SQAV idle clip uses 34 parts. The second airship’s
SQAV rig uses 66 keys for one clip and preserves propeller opacity.
Grogg’s SQAG rig stores Idle, AttackDragon, Attack, Death and ThrowItem.
Each pose uses signed 13.3 offsets to accommodate the falling rider
and a 16-bit opacity that includes inherited bone alpha. Older rigs
retain signed 10.6 offsets and fully opaque parts.
The guild, prison and gauntlet maps embed SQAI rigs for stationary residents
and SQAW rigs for pacing characters. Idle and Walk share part textures.
Residents wait 0.5 to 4 seconds before their first walk. A conversation
pauses the speaker’s patrol. The importer preserves `face-squally` and
its alias `look-at-squally` in record 101. On the temple road Chiron
turns toward Squally, as does Merlin in the sanctum. Patrols and scripted
movement keep control of the character’s direction while active.
The horse’s SQAP rig also preserves the different draw order of each clip.
The high trail lever uses an SQAL rig with Idle, PullBack and Reset clips.
Draw order within a clip stays fixed. Nonlinear curves are pending.

Omega preloads 34 map node arenas. Menus, rigs and maps share a
512 MiB sprite pool. Loading reuses a 32 MiB staging buffer. Movement,
floor contact and the camera use logical map coordinates.

After decoding a map texture at least 128 pixels wide with at least
16,384 pixels, the loader looks for repeated horizontal spans of up to
128 pixels. A 256 KiB index finds candidates across maps. The loader
compares every premultiplied pixel before sharing storage. A compact
sprite points to a table of offsets in the pool. The renderer follows
these offsets for clipped, scaled, flipped and rotated draws. Unscaled
opaque draws can still copy contiguous runs up to each span boundary.

The loader needs space for one fully decoded sprite before compacting it.
If the temporary offset table would exceed the pool, the sprite stays
flat. Sprite handles, SQM4 files and save formats are unchanged.

Swimmable water in Zones 2-0, 2-1, 2-2, 3-2, 3-4 and 3-5 uses one spring per 16 logical
units. The simulation runs at 60 Hz and interpolates between columns.
Entering the water sends a narrower, stronger wave than leaving it.
The first second suppresses player splashes during spawn. Background
ripples continue independently of the player and the swim hack.

The map importer stores the width and left edge in record 68. A node
marks its draw order so the software renderer can draw the surface and
translucent body between sprite layers. Rebuild the forest assets to
enable ripples. Older packs with a zero width keep their tiled water.

Collision supports a continuous floor, sloped ceilings and a second
walkable surface over the tunnel. The eastern lip extends 43 logical
units to the edge of the roof for collision.
The ridge uses a vertical collision edge at the lip of the cliff while
the renderer follows the original overhang. General polygon collision
is pending.

This is an exploration build. The ship intro, other NPCs, general combat,
audio, inventory and other menu destinations are pending.

The Omega tests cover profile selection, map decoding, slopes, jump and
landing, camera bounds, respawn, save validation, clip changes, looping,
rotated pixels and tutorial interactions. The Windows smoke runner prints PASS or FAIL for each of 447 scenarios.
A nonzero exit identifies the failed trip. Codes 1000–1005 indicate a setup,
startup probe or cleanup failure. Each run uses
isolated packs and saves. It exercises menu paths, slot isolation, restoration across launches,
write failure and retry, damaged saves, deletion, slot reuse, recruitment,
zone transitions, automatic checkpoint saves, recall after relaunch,
editing the puzzle answer, crossing the corridor, defeat recovery,
the training battle, walking past the defeated dummy after relaunch,
both directions of the Zone 1-2 crossing, recall from the lower path,
angle editing, crossing the swings, respawning after contact, reversing
the flask, losing the orc fight, crossing the lantern gate in both directions,
guild autosave and recall after relaunch, entering and leaving the hall,
key repeat suppression, out-of-range interaction, interrupting Marcel's
welcome, quest autosave, Sarude's introduction, the locked and open
portal, cancelling a Hexus play, defeat and retry, winning with mouse
and keyboard, drawing and retrying Aster's match, losing to Necron,
surrendering a round, playing MOV with both input methods, reopening
all four victory portals after relaunch, returning from each room and
finishing Sarude's quest across launches with and without the lessons.
The prison trips check key requirements, unlock autosave, held-key repeat
suppression, entry, Merlin's warning, interrupted visits, return and
re-entry across launches. They also check troll defeat, reversing both
effects, victory autosave and crossing the cleared encounter after reload.
Rescue scenarios interrupt and resume the gate conversation, cancel an
edit, try a wrong answer, recruit Guano, walk back through the prison
and cross the guild door in both directions. Guard trips check recruitment,
Shift and target requirements, dialogue blocking, autosave and repeat
attempts after reloading. Elbridge tests cover the lock, both directions
through the gate, Scrappy’s one-time dialogue and autosave, the lower
road, the cliff blocking the climb back up,
and recall to the town stone before and after relaunch. The house tests
cover both doorways, resuming inside, repeating Gramps’s warning and
blocking movement until the player dismisses it. Bridge trips check
both western crossings, reloading at the lower updraft, landing on the
east ledge, walking back over the shaft and recalling to the front street.
Hall trips check both door transitions and the east wall after reloading.
Palace trips interrupt and resume the audience from the start, verify
the completion autosave and repeat reminder, and return down the stairs.
Upper street tests cover both bridge directions, each guide before and
after the audience, the road boundary and recall across street levels.
Eastern trips cover the uphill crossing, Chiron’s warning, both gate
directions and independent life stones on either side of the gate.
Chest trips cover the crossing, climbing the slope, interaction range,
autosaving and retaining the same items after reloading and recall.
Cavern trips check the overhang, crossing after editing both trap groups,
the submerged cliff, swimming back onto the ledge and recalling from the far shaft.
IOU trips verify punch collection, autosave, relaunch and recall.
Island trips climb out of the eastern shaft, verify the second stone
autosave, reload on top, drop off both sides and recall from the rear path.
Island chest trips check range, opening with and without earlier rewards,
keeping the exact roll on relaunch and recalling to the second stone.
High trail trips check both directions of Bridge B, the tunnel below,
the trail boundaries, recall with either or neither stone active and a
round trip that preserves both chest rewards and the IOU. Bridge C trips
check both locked entrances, lever autosave, crossing both ways after
reload, the eastern bank approach and recall to the island. The group
fight trips check defeat, mid-fight reload, both hacks, victory autosave,
walking past the cleared encounter and raising the bridge afterward.
They compare the payout across reloads and check both a legacy victory
and a new victory with two chests and the cavern IOU. Quick Potion
trips check totem unlock, paused movement and recall, both input paths,
potion consumption across reloads and refusal at full HP or MP.
The combat potion trips start with 5 HP and 4 MP, throw both potions,
use Pound, win the fight and check inventory and the locked totem on reload.
East bank trips continue from an old save at the previous boundary, defeat
the Warrior and Troll, walk past them after reloading and recall to the
island with both payouts intact. Ledge trips test the rock face, the jump
past the horse, the second IOU autosave, the return jump and recall with
a ten-IOU wallet. Channel trips cover diving east, reloading underwater,
climbing the ridge, swimming back and recalling across the map boundary.
Waterfall trips verify the crossing in both directions, both enemy buffs,
flask reversal, the level 3 refill and the exact saved reward after a
return to the shaft and recall to the temple stone. Trips 233–235 dive into
the sanctum, save the spellbook, reload, revisit Merlin, cancel an edit
and activate the swim hack to return through the arch. Trips 236–238
swim to the high ledge, reload there, verify the rescue autosave, check
that the empty cage awards nothing and recall to the temple stone.
Trips 239–241 draw against the Troll, retry, win by overflow, replay
using the mouse and check both shrine prizes after recall. Trips 242–243
check Chiron’s dialogue and click target, the pocket autosave and the
one-time reward across launches. Trips 244–245 play two matches across
restarts and check the loss counter without taking his pocket loot.
Trips 246–249 use the swim hack to reach the high crossing, reload on
both sides and drop from the shelf onto the lower route.
Trips 250–251 open the metal chest and verify that trying again after a
restart leaves the save unchanged.
Trips 252–254 swim onto the temple stairs, reload and jump up a step,
then reload again and drop back to the lower passage.
Trips 255–256 open the temple chest and verify its saved contents and
unchanged save timestamp after a second interaction on reload.
Trips 257–258 reverse both Siphon Life casts, defeat the riders and
cross the cleared floor after a restart with the same drop roll.
Trips 259–261 enter the sky dock, resume on its floor and walk back to the upper stairs.
Trips 262–263 cancel a draft, solve the addition door, wait for its autosave
and verify that the unlocked door no longer captures Tab after a restart.
Trips 264–270 enter the wind hall, activate and recall to its stone, return
to the stairs, ride the first vent and resume on the middle landing.
Trips 271–275 load an earlier SQPZ record, depress the button, ascend all
three vents through the hatch and recall to the upper stone after restart.
Trip 276 edits the lower right log and rides the shaft to the middle landing.
Trips 277–281 collect all three loose IOUs and revisit the pickups after
restart. The ledge fixtures carry forward the previous pickup history.
Trips 282–284 spend two moves against Absorb, retry with the keyboard,
replay with the mouse and check that the prize survives recall.
Trips 285–288 smash the upper pair, reload the profile and verify that
mixed mana and IOU claims survive another punch and recall.
Trips 289–292 enter the shaman chamber, restart, return to the gallery,
reenter and punch a vase with a saved IOU claim.
Trips 293–294 edit Curse of Tongues, defeat both shamans, check the
autosave and walk past the encounter after a restart with the same loot.
Trips 295–299 load an SQH5 victory, cross to the landing, return,
reenter, activate the life stone and recall after a restart.
Trips 300–301 win the terrace fight, reload the victory and walk
past the guards while checking that the original loot roll survives.
Trips 302–306 cross the bridge in both directions, reload on the rear
stairs, smash the vase and recall to the landing. Trips 307–313
cross the upper bridge in both directions, jump to the first IOU,
recall and verify that reopening the gallery chest after a restart
keeps the same roll. They also exercise the chest inventory page.
Trips 314–316 load an SQH9 profile, collect Lycan’s gift, revisit
him after a restart and send Guano to pick his pocket. Trips
317–318 play two matches across a restart and check that the second
loss is recorded alongside the original gift and pocket roll.
Trips 319–323 ride the vent from an SQH9 save, jump across the gap,
climb the summit steps, break the vase and recall to the upper stone
from both sides of the bridge. Trips 324–326 lose the summit puzzle,
solve it with the keyboard and replay it with the mouse after a
restart, checking that the original reward survives. Trips 327–331
cross the skull door both ways, climb to Grogg, advance the dialogue
and reload to verify the conversation stays complete. Trip 332 reloads
a victory, walks past Grogg’s trigger and checks that the saved IOUs
and mana potion survive. Trips 333–334 break the cage, check the
rescue autosave and verify that a second punch after a restart no
longer opens dialogue. Trips 335–337 check the east door autosave,
the return trip and a locked door before Elriel’s rescue.
Trips 338–343 cross the unlocked gate, fly in both directions and
check the palace path and return door across restarts. Trips 344–348
return to Liana and stop after her thank-you line. Reloading keeps the
hat and starts Marcel’s warning. The runner interrupts the last line,
then finishes the conversation after another restart and checks that
the spellbook persists and movement resumes. Trips 349–350 redirect a
town downdraft east, reload the same spot and cancel a second edit.
Only the first trip should move Squally sideways. Trips 351–355 cancel
a quick warp, reach the shrine by keyboard, cross the Endian Forest
gate in both directions, then use the tornado icon to return to town.
Trips 356–357 reverse the wind, climb onto the north street, restart
and walk west to the gate. Trips 358–364 enter the Fields, quick warp to
the shrine and back, revisit Elbridge, then stop the crosswind and
check life stone recall across a restart. Trips 365–366 ride the second
shaft, edit Hot Potato, defeat both swordsmen and walk through the
cleared encounter after restarting with the original loot roll.
Trips 367–369 walk west, enter the cavern and return after a restart.
Trips 370–373 reenter, reach the lift, ride up, jump onto the walkway
and resume there after another restart. Trips 374–380 inspect the
locked display, solve the puzzle, take the AND card, reopen green and
cross the four gates with the reward still recorded. Trips 381–390
use the far cavern door in both directions, cross the bridge, activate
the upper stone and recall from the rear path after a restart.
Trips 391–395 cover capture and respawn, escape behind the boulder,
the completion autosave, recall and a return past the trigger.
Trips 396–405 cross the lake entrance in both directions, defeat the
island guards, reload on the island, activate the far stone and dive
beneath the island. They
open the submerged chest, verify that interacting again after reload
preserves the roll and recall the party to the far stone.
Trips 406–412 visit Matu twice, check both door spawns and verify
that Guano cannot reroll the pocket after a restart. Trips 413–418
play two matches against Matu across restarts and check the loss
count, pocket loot and lake chest after returning outside.
Trips 419–425 cross the lake boundary both ways, finish the mage
briefing, revisit Sarude and cross the trigger again after reloading.
Trips 426–428 climb over the shield and recall to the upper stone.
Trips 429–436 follow both paths into the wind tunnels and back,
activate the lower stone and verify recall under the overhang.
Trips 437–441 dive into the flooded chamber, open the chest, swim
back and repeat the crossing with the item already claimed.
Trips 442–447 ride the updrafts to the grotto chest, reload on its
ledge, claim the second reward and take the eastern drop back.
Temple road trips test dialogue movement locks, stone activation, autosave
and local recall after a restart. The rear passage trips check both
bridge endpoints, the IOU autosave, reloading and recall across layers.
Vase trips check random drops, previously claimed mana and IOUs, and
mana preservation when crossing back to the road.
