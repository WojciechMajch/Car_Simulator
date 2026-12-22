class_name GameLogo
extends Control
## "M DEAD MILES": the M is the Roman numeral for 1000, so it has serifs and the
## numeral's bars above and below; the words are plain block letters.

const LETTER_H := 60.0
## Letter: [width, strokes...], stroke centre lines, 14 wide.
const LETTERS := {
	"D": [40.0, [7, 0, 7, 60], [7, 7, 23, 7, 33, 17, 33, 43, 23, 53, 7, 53]],
	"E": [38.0, [7, 0, 7, 60], [7, 7, 38, 7], [7, 30, 33, 30], [7, 53, 38, 53]],
	"A": [40.0, [7, 60, 7, 17, 17, 7, 23, 7, 33, 17, 33, 60], [7, 38, 33, 38]],
	"M": [56.0, [7, 0, 7, 60], [49, 0, 49, 60], [7, 4, 28, 36, 49, 4]],
	"I": [14.0, [7, 0, 7, 60]],
	"L": [36.0, [7, 0, 7, 60], [7, 53, 36, 53]],
	"S": [40.0, [38, 7, 15, 7, 7, 15, 7, 22, 15, 30, 25, 30, 33, 38, 33, 45, 25, 53, 2, 53]],
}
const M_LIGHT := [
	[18, 0, 46, 0, 72, 70, 61, 98],
	[94, 0, 116, 0, 116, 100, 94, 100],
	[0, -20, 134, -20, 134, -10, 0, -10],
	[0, 110, 134, 110, 134, 120, 0, 120],
]
const M_SHADE := [
	[18, 0, 28, 0, 28, 100, 18, 100],
	[94, 0, 106, 0, 66, 98, 61, 98],
	[4, 0, 28, 0, 28, 8, 12, 8],
	[106, 0, 130, 0, 122, 8, 106, 8],
	[6, 100, 14, 92, 32, 92, 40, 100],
	[82, 100, 90, 92, 120, 92, 128, 100],
]


func _init() -> void:
	custom_minimum_size = Vector2(393, 144)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for pass_index in 2:
		var shadow: bool = pass_index == 0
		var move := Vector2(3, 4) if shadow else Vector2.ZERO
		var dark := Color(ArtPalette.color(ArtPalette.TIRE), 0.75)
		for part: Array in M_SHADE:
			_fill(part, Transform2D(0, move + Vector2(0, 20)), dark if shadow else ArtPalette.color(ArtPalette.MESA))
		for part: Array in M_LIGHT:
			_fill(part, Transform2D(0, move + Vector2(0, 20)), dark if shadow else ArtPalette.color(ArtPalette.MESA_LIGHT))
		_word("DEAD", Vector2(158, 0) + move, dark if shadow else ArtPalette.color(ArtPalette.PAINT_CREAM))
		_word("MILES", Vector2(158, 76) + move, dark if shadow else ArtPalette.color(ArtPalette.PAINT_CREAM))


func _word(word: String, at: Vector2, color: Color) -> void:
	var used := 0.0
	for letter in word:
		used += LETTERS[letter][0]
	var gap := (232.0 - used) / (word.length() - 1)
	for letter in word:
		for stroke: Array in LETTERS[letter].slice(1):
			for shape in Geometry2D.offset_polyline(_points(stroke), 7.0, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
				var clipped := Geometry2D.intersect_polygons(shape, PackedVector2Array([Vector2.ZERO, Vector2(80, 0), Vector2(80, LETTER_H), Vector2(0, LETTER_H)]))
				for piece in clipped:
					draw_colored_polygon(Transform2D(0, at) * piece, color)
		at.x += LETTERS[letter][0] + gap


func _fill(part: Array, where: Transform2D, color: Color) -> void:
	draw_colored_polygon(where * _points(part), color)


func _points(flat: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		points.append(Vector2(flat[i], flat[i + 1]))
	return points
