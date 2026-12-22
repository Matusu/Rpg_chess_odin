package chess

Move_Pattern :: struct { dirs: []Position, attack_dirs: []Position, slides: bool, distance: int }
PATTERNS := [Piece_Kind]Move_Pattern{
    .None = {},
    .Rook   = {
        dirs        = {{1,0},{-1,0},{0,1},{0,-1}},
        attack_dirs = {{1,0},{-1,0},{0,1},{0,-1}},
        slides = true, distance = 7 },
    .Knight = {
        dirs        = {{1,2},{2,1},{-1,2},{-1,-2},{1,-2},{2,-1},{-2,-1},{-2,1}},
        attack_dirs = {{1,2},{2,1},{-1,2},{-1,-2},{1,-2},{2,-1},{-2,-1},{-2,1}},
        slides = false, distance = 1 },
    .Pawn = {
        dirs        = {{0,1}},
        attack_dirs = {{1,1},{-1,1}},
        slides = true, distance = 1 },
    .Bishop = {
        dirs        = {{1,1},{-1,1},{1,-1},{-1,-1}},
        attack_dirs = {{1,1},{-1,1},{1,-1},{-1,-1}},
        slides = true, distance = 7 },
    .King = {
        dirs        = {{1,1},{-1,1},{1,-1},{-1,-1},{0,1},{0,-1},{1,0},{-1,0}},
        attack_dirs = {{1,1},{-1,1},{1,-1},{-1,-1},{0,1},{0,-1},{1,0},{-1,0}},
        slides = true, distance = 1 },
    .Queen = {
        dirs        = {{1,1},{-1,1},{1,-1},{-1,-1},{0,1},{0,-1},{1,0},{-1,0}},
        attack_dirs = {{1,1},{-1,1},{1,-1},{-1,-1},{0,1},{0,-1},{1,0},{-1,0}},
        slides = true, distance = 7 },
}

Action :: struct {
    from, to: Position,
    kind: Action_Kind,
}

Action_Kind :: union {
    Move_Action,
    Attack_Action,
    En_Passant_Action,
    Promote_Action,
    Castle_Action,
}

rules_is_legal_move :: proc(gs: GameState, p: Piece, to: Position, moves: []Position) -> bool {
    for move in moves {
        if to == move do return true
    }
    return false
}

rules_on_board :: proc(p: Position) -> bool {
    return p.x >= 0 && p.x < 8 && p.y >= 0 && p.y < 8
}

rules_has_dir :: proc(dirs: []Position, dir: Position) -> bool {
    for d in dirs do if d == dir do return true
    return false
}

rules_generate_moves :: proc(gs: GameState, from: Position, allocator := context.allocator) -> []Position {
    pid, ok := board_get_piece_at(gs.board, from)
    if !ok do return nil
    p := gs.board.Pieces[pid]

    moves := make([dynamic]Position, allocator)
    pattern := PATTERNS[p.kind]
    direction := gs.currentPlayer == .White ? 1 : -1;

    for dir in pattern.dirs {
        can_attack := rules_has_dir(pattern.attack_dirs, dir)
        for step in 1..=pattern.distance {
            to := Position{from.x + dir.x * step, from.y + direction * dir.y * step}
            if !rules_on_board(to) do break

            if tid, occupied := board_get_piece_at(gs.board, to); occupied {
                target := gs.board.Pieces[tid]
                if can_attack && target.color != p.color do append(&moves, to)
                if pattern.slides do break;
                continue
            }
            append(&moves, to)
        }
    }

    for dir in pattern.attack_dirs {
        if rules_has_dir(pattern.dirs, dir) do continue
        for step in 1..=pattern.distance {
            to := Position{from.x + dir.x * step, from.y + direction * dir.y * step}
            if !rules_on_board(to) do break

            if tid, occupied := board_get_piece_at(gs.board, to); occupied {
                target := gs.board.Pieces[tid]
                if target.color != p.color do append(&moves, to)
                if pattern.slides do break;
            }
        }
    }

    switch p.kind {
        case .None:
        case .Pawn:
            rules_pawn_rules(p, direction, from, &moves)
        case .Bishop:
        case .Knight:
        case .Rook:
        case .Queen:
        case .King:
    }
    return moves[:]
}

rules_pawn_rules :: proc(p: Piece, dir: int, from: Position, out: ^[dynamic]Position) {
    if !p.has_moved do append(out, Position{ from.x, from.y + dir * 2})
}
