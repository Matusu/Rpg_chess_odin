package chess

Move_Intent :: struct { from: Position, to: Position }
End_Turn_Intent :: struct {}

Intent :: union {
    Move_Intent,
    End_Turn_Intent,
}

intent_resolve :: proc(gs: GameState, intent: Intent, out: ^[dynamic]Game_Event) -> bool {
    switch i in intent {
        case Move_Intent:
            intent_resolve_move_intent(gs, i, out)
        case End_Turn_Intent:
            intent_resolve_end_turn_intent(gs, i, out)
    }
    return true
}

intent_resolve_move_intent :: proc(gs: GameState, i: Move_Intent, out: ^[dynamic]Game_Event) {
    pFrom, isPieceFrom := board_get_piece_at(gs.board, i.from)
    pTo, isPieceTo := board_get_piece_at(gs.board, i.to)

    if !isPieceFrom do return

    moves := rules_generate_moves(gs, i.from)
    defer delete(moves)
    if !rules_is_legal_move(gs, gs.board.Pieces[pFrom], i.to, moves) do return

    if isPieceTo do append(out, Attack_Event{ i.from, i.to, 1})
    else do append(out, Move_Event{ i.from, i.to })
    
    append(out, Turn_Change_Event{})
}

intent_resolve_end_turn_intent :: proc(gs:GameState, i: End_Turn_Intent, out: ^[dynamic]Game_Event) {
    append(out, Turn_Change_Event{}) 
}
