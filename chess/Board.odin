package chess

Board :: struct {
    Pieces: [32]Piece,
    Squares: [8][8]Maybe(int),
}

board_get_piece_at :: proc(b: Board, pos: Position) -> (int, bool){
    return b.Squares[pos.y][pos.x].?
}

board_place_piece :: proc(b: ^Board, pos: Position, newP: int) {
    p, ok := board_get_piece_at(b^, pos)
    if !ok do b.Squares[pos.y][pos.x] = newP
}

board_remove_piece :: proc(b: ^Board, pos: Position) {
    b.Squares[pos.y][pos.x] = nil
}

board_move :: proc(b: ^Board, from, to: Position) {
    p, ok := b.Squares[from.y][from.x].?
    if !ok do return
    board_remove_piece(b, from)
    board_place_piece(b, to, p)
}
