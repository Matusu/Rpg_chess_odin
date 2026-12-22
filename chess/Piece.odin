package chess

Piece_Kind :: enum u8 { None, Pawn, Knight, Bishop, Rook, Queen, King }
Color :: enum u8 { White, Black }

Piece :: struct {
    id: int,
    kind: Piece_Kind,
    color: Color,
    has_moved: bool,
    health: int,
    spriteId: int,
}

