# Called inside Write-Hexus to share the board drawing helpers.
function Write-SarudePieces {
    # 2..18 attack faces and operations. Field and hand use the same art.
    foreach ($key in 0..16) {
        $suit = [int][Math]::Floor($key/5)
        $value = $key%5
        $type = @('Binary','Decimal','Hex','Special')[$suit]
        $file = if ($key -eq 15) { 'Mov' } elseif ($key -eq 16) { 'Addition' } else { "$value" }
        $color = @($blue,$paper,$green,$gold)[$suit]
        Write-Piece 36 58 {
            Draw-Picture "$deck/$type/$file.png" 0 0 36 58
            Draw-Box 0 40 36 18 '#120f1b'
            if ($key -ge 15) {
                $label = if ($key -eq 15) { 'MOV' } else { 'ADD' }
                Draw-TextBox $label 0 39 36 18 11 $gold
            }
            Draw-Rim 1 1 34 56 $color 1
        }
    }
    # 19..66 live four-bit attack labels in each row's base.
    foreach ($suit in 0..2) {
        foreach ($value in 0..15) {
            $label = [Convert]::ToString($value,@(2,10,16)[$suit]).ToUpperInvariant()
            if ($suit -eq 0) { $label = $label.PadLeft(4,'0') }
            Write-Piece 34 16 {
                Draw-Box 0 0 34 16 '#120f1b'
                Draw-TextBox $label -2 -1 38 18 11 $colors[$suit]
            }
        }
    }
    foreach ($digit in 0..9) { Write-Piece 13 22 { Draw-TextBox $digit -2 0 17 22 16 $paper } }
    foreach ($digit in 0..9) { Write-Piece 23 42 { Draw-TextBox $digit -4 0 31 42 34 $paper } }
    foreach ($alive in 0..2) { Write-Piece 70 24 { Draw-TextBox "$alive  /  2" 0 0 70 24 16 $paper } }
    foreach ($color in $gold,$blue) { Write-Piece 40 62 { Draw-Rim 1 1 38 60 $color 2 } }
    foreach ($label in 'PASSED','YOUR TURN') { Write-Piece 108 22 { Draw-TextBox $label 0 0 108 22 12 $green } }

    # 94..110 right panel. Match counters are overlaid at runtime.
    function Write-Action($Heading,$Body,$Tip,$Button) {
        Write-Piece 218 516 {
            Draw-Box 0 0 218 516 '#15111e' 242
            Draw-Rim 1 1 215 513 '#93724d'
            Draw-TextBox 'ROUND' 49 15 93 30 14 $gold
            Draw-Box 18 55 182 1 '#95724b'
            Draw-TextBox $Heading 4 67 210 37 21 $paper
            Draw-TextBox $Body 13 110 192 166 15 $paper 'Regular'
            Draw-Box 18 283 182 1 '#95724b'
            Draw-TextBox 'HAND' 80 287 54 22 11 $gold
            Draw-TextBox 'DECK' 144 287 56 22 11 $gold
            Draw-TextBox 'SARUDE' 10 310 67 22 12 $blue
            Draw-TextBox 'SQUALLY' 10 334 67 22 12 $green
            Draw-TextBox $Tip 4 364 210 28 13 $gold
            Draw-Box 14 404 190 54 '#694523'
            Draw-Rim 14 404 190 54 $gold
            Draw-TextBox $Button 10 404 198 54 15 $paper
            Draw-TextBox '←  →    Browse     Enter    Pick' 1 469 216 32 12 '#d3c6ba'
        }
    }
    Write-Action 'Opening hand' 'Choose up to three cards to replace. Click a card or use its number. Keep the rest to start the round.' '3 swaps left' 'Space    Keep hand'
    Write-Action 'Opening hand' 'Choose another card to replace or keep your current hand.' '2 swaps left' 'Space    Keep hand'
    Write-Action 'Your hand' 'You can replace one card before this round begins. The first player is decided after you finish.' '1 swap left' 'Space    Keep hand'
    Write-Action 'Your turn' 'Play up to two cards. Numbers score in their matching row. Pass to stop playing for the rest of this round.' '2 plays left' 'P    Pass'
    Write-Action 'Your turn' 'Play one more card or pass for the rest of this round. Each turn earns a draw next round.' '1 play left' 'P    Pass'
    Write-Action 'Last stand' 'Sarude has passed. Play as many cards as you need to take the lead. Passing now ends the round.' 'Sarude has passed' 'P    Pass'
    Write-Action 'Take the round' (Read-GuildString '../Hexus/Tutorials/Sarude/ClaimWin') 'Sarude has passed' 'P    Claim round'
    Write-Action 'Sarude plays' 'Watch the scores. The first player to lose two lives loses the match. A tie costs both players a life.' 'Opponent turn' 'Thinking...'
    Write-Action 'MOV source' 'Choose one of your field cards. MOV copies its value onto another card.' 'Click a field card' 'Esc    Cancel'
    Write-Action 'ADD source' 'Choose one of your field cards. ADD adds its value to another card. Values wrap from 15 to 0.' 'Click a field card' 'Esc    Cancel'
    Write-Action 'Pick a target' 'The blue card is the source. Pick another card on either side to apply the operation.' 'Click a field card' 'Esc    Back'
    Write-Action 'Round won' 'Sarude loses one life. Keep unplayed cards and draw a card for each turn you took.' 'Next deal' 'Space    Continue'
    Write-Action 'Round lost' 'You lose one life. Keep unplayed cards and draw a card for each turn you took.' 'Next deal' 'Space    Continue'
    Write-Action 'Round tied' 'Both players lose one life. The next round will decide the match.' 'Next deal' 'Space    Continue'
    Write-Action 'Victory' 'Sarude has lost both lives. Return to the guild entrance to hear what comes next.' 'Match over' 'Space    Continue'
    Write-Action 'Defeat' 'You lost both lives. Talk to Sarude to continue your training.' 'Match over' 'Space    Continue'
    Write-Action 'Draw' 'You both lost your last life. Talk to Sarude to continue your training.' 'Match over' 'Space    Continue'

    Write-Objective (Read-GuildString 'Objectives/EndianForest/EF_ExplorePrison') 43
    $folder = 'Quests/EndianForest/HexusGauntlet/Sarude'
    foreach ($key in 'K_IChallengeYou','M_WellDone','M_ValliantEffort','N_WeBroughtYouHere','O_CompleteYourTraining','P_LearnMoreOfTheseMonsters') {
        $text = (Read-GuildString "$folder/$key").Replace('%s1','Scrappy')
        Write-Dialogue 'Sarude' $text 'Npcs/Mages/Sarude' 'Space or Enter to continue' 43
    }
    Write-Dialogue 'Rewards' 'Mages Guild prison key and one MOV card received. Hold I to inspect your rewards.' 'Npcs/Mages/Sarude' 'Space or Enter to return' 43
    Write-Dialogue 'Sarude' (Read-GuildString '../Hexus/Tutorials/Sarude/RealMatch') 'Npcs/Mages/Sarude' 'Space or Enter to deal' 43
    Write-Action 'Need two cards' 'Operations need a source on your field and a different target. Play a number first or pass.' 'Select another card' 'P    Pass'
    foreach ($arrow in '‹','›') {
        Write-Piece 25 64 {
            Draw-Box 0 0 25 64 '#38271d'
            Draw-TextBox $arrow 0 0 25 64 24 $gold
        }
    }
    # The two reward panels use distinct map records outside the board atlas.
    foreach ($kind in 47,48) {
        $status = if ($kind -eq 47) { 'Use at the guild prison door' } else { 'Prison door unlocked' }
        Write-Piece 340 204 {
            Draw-Box 0 0 340 204 '#181328' 244
            Draw-Box 0 0 3 204 '#daa520'
            Draw-TextBox 'GUILD REWARDS' 6 7 330 25 15 $gold
            Draw-Box 16 38 308 1 '#71583c'
            Draw-Picture "$art/Items/Keys/KEY 2.png" 18 47 58 58
            Draw-TextBox 'Mages Guild prison key' 82 48 242 28 17 $paper
            Draw-TextBox $status 82 77 242 22 14 $green 'Regular'
            Draw-Box 16 115 308 1 '#71583c'
            Draw-Picture "$deck/Special/Mov.png" 26 126 42 66
            Draw-TextBox 'MOV    × 1' 82 130 242 24 17 $paper
            Draw-TextBox 'Copy a card''s value' 82 157 242 24 14 $blue 'Regular'
        }
    }
}
