package chess
import "core:fmt"

Game :: struct {
    Game_State: GameState,
    Game_Events: [dynamic]Game_Event,
}

BACK_RANK :: [8]Piece_Kind{ .Rook, .Knight, .Bishop, .Queen, .King, .Bishop, .Knight, .Rook }

game_resolve_intent :: proc(g: ^Game, i: Intent) {
    intent_resolve(g.Game_State, i, &g.Game_Events)
    for event in g.Game_Events{
        fmt.println("event processing")
        gamestate_apply(&g.Game_State, event, &g.Game_Events)
    }
    clear(&g.Game_Events)
}

game_init :: proc(game: ^Game) {
    game.Game_State = {}
    clear(&game.Game_Events)

    gs := &game.Game_State
    gs.currentPlayer = .White

    next_id := 0
    add :: proc(b: ^Board, id: ^int, kind: Piece_Kind, color: Color, pos: Position) {
        b.Pieces[id^] = Piece{
            id       = id^,
            kind     = kind,
            color    = color,
            health   = 1,
        }
        b.Squares[pos.y][pos.x] = id^
        id^ += 1
    }

    back := BACK_RANK
    for x in 0..<8 {
        add(&gs.board, &next_id, back[x], .White, {x, 0})
        add(&gs.board, &next_id, .Pawn,   .White, {x, 1})
        add(&gs.board, &next_id, .Pawn,   .Black, {x, 6})
        add(&gs.board, &next_id, back[x], .Black, {x, 7})
    }
}

game_destroy :: proc(game: ^Game) {
    delete(game.Game_Events)
}
