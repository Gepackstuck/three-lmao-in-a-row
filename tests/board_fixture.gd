class_name BoardFixture
extends RefCounted

const SYMBOL_TO_TYPE := {
	"R": GridManager.PieceType.RED,
	"B": GridManager.PieceType.BLUE,
	"G": GridManager.PieceType.GREEN,
	"Y": GridManager.PieceType.YELLOW,
	"P": GridManager.PieceType.PURPLE,
	"O": GridManager.PieceType.ORANGE,
	".": GridManager.EMPTY,
}

const TYPE_TO_SYMBOL := {
	GridManager.PieceType.RED: "R",
	GridManager.PieceType.BLUE: "B",
	GridManager.PieceType.GREEN: "G",
	GridManager.PieceType.YELLOW: "Y",
	GridManager.PieceType.PURPLE: "P",
	GridManager.PieceType.ORANGE: "O",
	GridManager.EMPTY: ".",
}


static func from_layout(lines: PackedStringArray) -> GridManager:
	assert(lines.size() > 0, "Layout must contain at least one row.")
	var width := lines[0].length()
	var grid := GridManager.new(Vector2i(width, lines.size()))
	for y in lines.size():
		assert(lines[y].length() == width, "All layout rows must have equal length.")
		for x in width:
			var symbol := lines[y].substr(x, 1)
			assert(SYMBOL_TO_TYPE.has(symbol), "Unknown layout symbol: %s" % symbol)
			grid.set_piece(Vector2i(x, y), SYMBOL_TO_TYPE[symbol])
	return grid


static func layout_of(grid: GridManager) -> PackedStringArray:
	var lines := PackedStringArray()
	for y in grid.height:
		var line := ""
		for x in grid.width:
			line += str(TYPE_TO_SYMBOL[grid.get_piece(Vector2i(x, y))])
		lines.append(line)
	return lines
