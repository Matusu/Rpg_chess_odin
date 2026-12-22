package main

// Run from the chess folder:  odin run demo

import "core:fmt"
import ch ".."
import fe "../../frontend"


to_cell :: proc(p: ch.Position) -> fe.Cell { return {p.x, p.y} }
to_pos  :: proc(c: fe.Cell) -> ch.Position { return {c.x, c.y} }

to_fe_side :: proc(c: ch.Color) -> fe.Side {
    return c == .White ? .White : .Black
}

to_fe_kind :: proc(k: ch.Piece_Kind) -> fe.Piece_Type {
    switch k {
    case .Pawn:   return .Pawn
    case .Knight: return .Knight
    case .Bishop: return .Bishop
    case .Rook:   return .Rook
    case .Queen:  return .Queen
    case .King:   return .King
    case .None:
    }
    return .Pawn
}

// Builds what the frontend should draw straight from the game state:
// every square holding a piece id gets that piece, nil squares stay empty.
board_view :: proc(gs: ch.GameState) -> fe.Board_View {
    view: fe.Board_View
    for y in 0..<8 {
        for x in 0..<8 {
            id, ok := gs.board.Squares[y][x].?
            if !ok do continue
            p := gs.board.Pieces[id]
            view[y][x] = fe.Piece_View{ kind = to_fe_kind(p.kind), side = to_fe_side(p.color) }
        }
    }
    return view
}

main :: proc() {
    game: ch.Game
    ch.game_init(&game)
    defer ch.game_destroy(&game)

    fe.init("RPG Chess", 80)
    defer fe.shutdown()
    fe.load_textures("assets") // optional; lettered discs otherwise

    fe.set_board(board_view(game.Game_State))

    for !fe.should_close() {
        if ev, ok := fe.poll_input(); ok {
            handle_input(&game, ev)
        }
        fe.set_board(board_view(game.Game_State))
        fe.set_status(fmt.tprintf("%v to move", game.Game_State.currentPlayer))
        fe.draw()
    }
}

handle_input :: proc(game: ^ch.Game, ev: fe.Input_Event) {
    switch e in ev {
    case fe.Drag_Start:
        is_players_piece := ch.gamestate_is_players_piece(game.Game_State, to_pos(e.from))
        if !is_players_piece do return
        moves := ch.rules_generate_moves(game.Game_State, to_pos(e.from), context.temp_allocator)
        cells := make([]fe.Cell, len(moves), context.temp_allocator)
        for m, i in moves do cells[i] = to_cell(m)
        fe.set_highlights(cells)

    case fe.Drop:
        is_players_piece := ch.gamestate_is_players_piece(game.Game_State, to_pos(e.from))
        if !is_players_piece do return
        intent: ch.Intent = ch.Move_Intent{ from = to_pos(e.from), to = to_pos(e.to) }
        ch.game_resolve_intent(game, intent)
        fe.clear_highlights()

    case fe.Drag_Cancel:
        fe.clear_highlights()
    }
}
