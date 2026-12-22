package frontend

// Front end for the chess game: window, board rendering, drag & drop input.
// It holds no game state of its own. Every frame the game hands it a
// Board_View (what stands on each square) and it draws exactly that.
// The game reads Input_Events from it and turns them into Intents.
//
// Coordinates: Cell{x, y}, x = file 0..7 (a..h), y = rank 0..7 (1..8).
// Board_View is indexed [y][x] like the game's Squares; y = 0 is drawn
// at the bottom (white's side).

import "core:strings"
import rl "vendor:raylib"

Cell :: struct { x, y: int }

Piece_Type :: enum u8 { Pawn, Knight, Bishop, Rook, Queen, King }
Side :: enum u8 { White, Black }

Piece_View :: struct {
	kind: Piece_Type,
	side: Side,
}

Board_View :: [8][8]Maybe(Piece_View) // [y][x]

// ---- input events returned by poll_input -------------------------------

Drag_Start  :: struct { from: Cell }
Drop        :: struct { from, to: Cell } // the game decides if it's legal
Drag_Cancel :: struct { from: Cell }     // dropped off board / on same cell

Input_Event :: union { Drag_Start, Drop, Drag_Cancel }

// ---- internal state ----------------------------------------------------

@(private)
State :: struct {
	square:      f32,
	margin:      f32,
	status_h:    f32,
	flipped:     bool,
	board:       Board_View,
	textures:    [Side][Piece_Type]rl.Texture2D,
	highlights:  [dynamic]Cell,
	dragging:    bool,
	drag_from:   Cell,
	drag_offset: rl.Vector2,
	status:      string,
}

@(private)
s: State

LIGHT_SQ  :: rl.Color{238, 238, 210, 255}
DARK_SQ   :: rl.Color{118, 150, 86, 255}
BG        :: rl.Color{40, 40, 46, 255}
LABEL     :: rl.Color{200, 200, 200, 255}
HILITE    :: rl.Color{20, 20, 20, 70}
SOURCE_SQ :: rl.Color{246, 246, 105, 150}
HOVER_SQ  :: rl.Color{255, 255, 255, 60}

// ---- lifecycle ---------------------------------------------------------

init :: proc(title: cstring = "RPG Chess", square_size: int = 80) {
	s.square   = f32(square_size)
	s.margin   = 28
	s.status_h = 36
	w := i32(8 * s.square + 2 * s.margin)
	h := i32(8 * s.square + 2 * s.margin + s.status_h)
	rl.SetConfigFlags({.MSAA_4X_HINT, .VSYNC_HINT})
	rl.InitWindow(w, h, title)
	rl.SetTargetFPS(60)
}

shutdown :: proc() {
	for side in Side {
		for kind in Piece_Type {
			if s.textures[side][kind].id != 0 do rl.UnloadTexture(s.textures[side][kind])
		}
	}
	delete(s.highlights)
	delete(s.status)
	rl.CloseWindow()
}

should_close :: proc() -> bool {
	return rl.WindowShouldClose()
}

// Loads "<dir>/white_pawn.png", "<dir>/black_king.png", ...
// Missing files are fine: those pieces are drawn as lettered discs.
// Returns how many textures were loaded.
load_textures :: proc(dir: string) -> int {
	side_names := [Side]string{ .White = "white", .Black = "black" }
	kind_names := [Piece_Type]string{
		.Pawn = "pawn", .Knight = "knight", .Bishop = "bishop",
		.Rook = "rook", .Queen = "queen", .King = "king",
	}
	loaded := 0
	for side in Side {
		for kind in Piece_Type {
			path := strings.clone_to_cstring(
				strings.concatenate({dir, "/", side_names[side], "_", kind_names[kind], ".png"}, context.temp_allocator),
				context.temp_allocator,
			)
			if !rl.FileExists(path) do continue
			tex := rl.LoadTexture(path)
			if tex.id == 0 do continue
			rl.SetTextureFilter(tex, .BILINEAR)
			s.textures[side][kind] = tex
			loaded += 1
		}
	}
	return loaded
}

set_flipped :: proc(flipped: bool) {
	s.flipped = flipped
}

// ---- board, highlights, status -----------------------------------------

// Tell the frontend what is on the board. Call whenever the game state
// changes (calling it every frame is fine, it's just a copy).
set_board :: proc(view: Board_View) {
	s.board = view
	// the dragged piece vanished (e.g. state reset) -> stop dragging
	if s.dragging && piece_at(s.drag_from) == nil do s.dragging = false
}

piece_at :: proc(c: Cell) -> Maybe(Piece_View) {
	if !on_board(c) do return nil
	return s.board[c.y][c.x]
}

// Marks cells (e.g. legal moves). Empty cells get a dot, occupied a ring.
set_highlights :: proc(cells: []Cell) {
	clear(&s.highlights)
	append(&s.highlights, ..cells)
}

clear_highlights :: proc() {
	clear(&s.highlights)
}

set_status :: proc(text: string) {
	delete(s.status)
	s.status = strings.clone(text)
}

// ---- input -------------------------------------------------------------

// Call once per frame before draw(). Returns at most one event.
poll_input :: proc() -> (Input_Event, bool) {
	mouse := rl.GetMousePosition()

	if !s.dragging && rl.IsMouseButtonPressed(.LEFT) {
		cell, ok := pixel_to_cell(mouse)
		if !ok || piece_at(cell) == nil do return nil, false
		s.dragging = true
		s.drag_from = cell
		s.drag_offset = mouse - cell_to_pixel(cell)
		return Drag_Start{ cell }, true
	}

	if s.dragging && rl.IsMouseButtonReleased(.LEFT) {
		s.dragging = false
		from := s.drag_from
		to, ok := pixel_to_cell(mouse)
		if !ok || to == from do return Drag_Cancel{ from }, true
		return Drop{ from, to }, true
	}

	return nil, false
}

// Cell under the mouse, if any.
hovered_cell :: proc() -> (Cell, bool) {
	return pixel_to_cell(rl.GetMousePosition())
}

is_dragging :: proc() -> bool {
	return s.dragging
}

// ---- drawing -----------------------------------------------------------

draw :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(BG)

	draw_board()
	draw_highlights()

	for y in 0 ..< 8 {
		for x in 0 ..< 8 {
			c := Cell{x, y}
			if s.dragging && c == s.drag_from do continue
			if p, ok := s.board[y][x].?; ok do draw_piece(p, cell_to_pixel(c), false)
		}
	}
	if s.dragging {
		if p, ok := piece_at(s.drag_from).?; ok {
			draw_piece(p, rl.GetMousePosition() - s.drag_offset, true)
		}
	}

	draw_status()

	rl.EndDrawing()
	free_all(context.temp_allocator)
}

@(private)
draw_board :: proc() {
	sq := s.square
	for y in 0 ..< 8 {
		for x in 0 ..< 8 {
			color := (x + y) % 2 == 0 ? DARK_SQ : LIGHT_SQ // a1 is dark
			rl.DrawRectangleV(cell_to_pixel({x, y}), {sq, sq}, color)
		}
	}

	if s.dragging {
		rl.DrawRectangleV(cell_to_pixel(s.drag_from), {sq, sq}, SOURCE_SQ)
		if hc, ok := hovered_cell(); ok do rl.DrawRectangleV(cell_to_pixel(hc), {sq, sq}, HOVER_SQ)
	}

	files := [8]cstring{"a", "b", "c", "d", "e", "f", "g", "h"}
	ranks := [8]cstring{"1", "2", "3", "4", "5", "6", "7", "8"}
	fs: i32 = 16
	for i in 0 ..< 8 {
		col := cell_to_pixel({i, 0})
		fw := f32(rl.MeasureText(files[i], fs))
		rl.DrawText(files[i], i32(col.x + sq / 2 - fw / 2), i32(s.margin + 8 * sq + 6), fs, LABEL)

		row := cell_to_pixel({0, i})
		rw := f32(rl.MeasureText(ranks[i], fs))
		rl.DrawText(ranks[i], i32(s.margin / 2 - rw / 2), i32(row.y + sq / 2 - f32(fs) / 2), fs, LABEL)
	}
}

@(private)
draw_highlights :: proc() {
	sq := s.square
	for c in s.highlights {
		center := cell_to_pixel(c) + {sq / 2, sq / 2}
		if piece_at(c) != nil {
			rl.DrawRing(center, sq * 0.40, sq * 0.48, 0, 360, 48, HILITE)
		} else {
			rl.DrawCircleV(center, sq * 0.15, HILITE)
		}
	}
}

@(private)
draw_piece :: proc(p: Piece_View, top_left: rl.Vector2, lifted: bool) {
	sq := s.square
	scale: f32 = lifted ? 1.12 : 1.0
	size := sq * scale
	pos := top_left - {(size - sq) / 2, (size - sq) / 2}

	tex := s.textures[p.side][p.kind]
	if tex.id != 0 {
		src := rl.Rectangle{0, 0, f32(tex.width), f32(tex.height)}
		dst := rl.Rectangle{pos.x, pos.y, size, size}
		rl.DrawTexturePro(tex, src, dst, {0, 0}, 0, rl.WHITE)
		return
	}

	// fallback: lettered disc
	letters := [Piece_Type]cstring{
		.Pawn = "P", .Knight = "N", .Bishop = "B", .Rook = "R", .Queen = "Q", .King = "K",
	}
	fill, ink: rl.Color
	switch p.side {
	case .White: fill, ink = {245, 245, 235, 255}, {30, 30, 30, 255}
	case .Black: fill, ink = {35, 35, 40, 255}, {235, 235, 235, 255}
	}
	center := pos + {size / 2, size / 2}
	r := size * 0.38
	if lifted do rl.DrawCircleV(center + {3, 5}, r, {0, 0, 0, 80}) // shadow
	rl.DrawCircleV(center, r + 2, ink)
	rl.DrawCircleV(center, r, fill)
	fs := i32(size * 0.42)
	tw := f32(rl.MeasureText(letters[p.kind], fs))
	rl.DrawText(letters[p.kind], i32(center.x - tw / 2), i32(center.y - f32(fs) / 2), fs, ink)
}

@(private)
draw_status :: proc() {
	if len(s.status) == 0 do return
	text := strings.clone_to_cstring(s.status, context.temp_allocator)
	y := i32(8 * s.square + 2 * s.margin + (s.status_h - 20) / 2)
	rl.DrawText(text, i32(s.margin), y, 20, LABEL)
}

// ---- coordinate helpers ------------------------------------------------

on_board :: proc(c: Cell) -> bool {
	return c.x >= 0 && c.x < 8 && c.y >= 0 && c.y < 8
}

cell_to_pixel :: proc(c: Cell) -> rl.Vector2 {
	col, row := c.x, 7 - c.y
	if s.flipped do col, row = 7 - c.x, c.y
	return {s.margin + f32(col) * s.square, s.margin + f32(row) * s.square}
}

pixel_to_cell :: proc(p: rl.Vector2) -> (Cell, bool) {
	lx := p.x - s.margin
	ly := p.y - s.margin
	if lx < 0 || ly < 0 || lx >= 8 * s.square || ly >= 8 * s.square do return {}, false
	col := int(lx / s.square)
	row := int(ly / s.square)
	if s.flipped do return {7 - col, row}, true
	return {col, 7 - row}, true
}

cell_name :: proc(c: Cell, allocator := context.temp_allocator) -> string {
	buf := make([]u8, 2, allocator)
	buf[0] = u8('a' + c.x)
	buf[1] = u8('1' + c.y)
	return string(buf)
}
