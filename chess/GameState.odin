package chess

Move_Event :: struct{ from: Position, to: Position }
Turn_Change_Event :: struct{ new_player: Color }
Attack_Event :: struct { attacker, target: Position, damage: int }
Death_Event :: struct { at: Position }
Cast_Sepll_Event :: struct { caster, target: Position }

Game_Event :: union {
    Move_Event,
    Turn_Change_Event,
    Attack_Event,
    Death_Event,
    Cast_Sepll_Event,
}

GameState :: struct {
    board: Board,
    currentPlayer: Color,
}

gamestate_end_turn :: proc(gs: ^GameState) -> Color {
    gs.currentPlayer = gs.currentPlayer == .White ? .Black : .White
    return gs.currentPlayer
}

gamestate_attack_piece :: proc(gs: GameState, attacker: Position, target: Position, damage: int, out: ^[dynamic]Game_Event) {
    att, isAtt := board_get_piece_at(gs.board, attacker)
    tar, isTar := board_get_piece_at(gs.board, target)

    if !isAtt || !isTar do return

    attPiece := gs.board.Pieces[att]
    tarPiece := gs.board.Pieces[tar]

    tarPiece.health -= damage

    append(out, Death_Event{ at = target})
    if tarPiece.health <= 0 {
        append(out, Move_Event{ from = attacker, to = target })
    }
}

gamestate_is_players_piece :: proc(gs: GameState, from: Position) -> bool {
    p, ok := board_get_piece_at(gs.board, from)
    if !ok do return false
    return gs.board.Pieces[p].color == gs.currentPlayer
}

gamestate_move_piece :: proc(gs: ^GameState, from: Position, to: Position) {
    board_move(&gs.board, from, to)
    p, ok := board_get_piece_at(gs.board, to)
    if ok do gs.board.Pieces[p].has_moved = true
}

gamestate_apply :: proc(gs: ^GameState, event: Game_Event, out: ^[dynamic]Game_Event) {
    switch e in event {
        case Move_Event:
            gamestate_move_piece(gs, e.from, e.to)
        case Turn_Change_Event:
            gamestate_end_turn(gs)
        case Attack_Event:
            gamestate_attack_piece(gs^, e.attacker, e.target, e.damage, out)
        case Death_Event:
            board_remove_piece(&gs.board, e.at)
        case Cast_Sepll_Event:
    }
}
