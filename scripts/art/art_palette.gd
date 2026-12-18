class_name ArtPalette
extends RefCounted
## The one colour palette of the low-poly look (docs/ART_STYLE.md). Colours
## are sRGB; `resources/art/palette.png` is generated from COLORS by
## tools/build_palette.gd (8 columns x 4 rows, index = row * 8 + column).

const PNG_PATH := "res://resources/art/palette.png"
const COLUMNS := 8
const CELL := 16

enum {
	SAND_LIGHT, SAND, SAND_WARM, SAND_SHADOW, MESA_LIGHT, MESA, ROCK_RED, ROCK_DARK,
	SKY_HORIZON, SKY, SKY_TOP, CLOUD, WATER_SHALLOW, WATER, WATER_DEEP, BEACH_WET,
	DRY_GRASS, DRY_BUSH, ACACIA, CACTUS, RUST_LIGHT, RUST, RUST_DARK, STEEL,
	WOOD_LIGHT, WOOD_DARK, PAINT_RED, PAINT_YELLOW, PAINT_BLUE, PAINT_CREAM, ASPHALT, TIRE,
}

const COLORS: PackedColorArray = [
	Color("#f2d6aa"), Color("#e7bb8b"), Color("#d99f6c"), Color("#b57f58"),
	Color("#e8a672"), Color("#c9764a"), Color("#a3573a"), Color("#6e3e31"),
	Color("#dceef7"), Color("#a8d4ef"), Color("#6fb3e2"), Color("#f7f4ee"),
	Color("#8fdccb"), Color("#4bb5b0"), Color("#2c8590"), Color("#d7c29a"),
	Color("#d2b77a"), Color("#a39a5b"), Color("#7c7a44"), Color("#5d6e43"),
	Color("#c06d3e"), Color("#8f4c31"), Color("#5b392d"), Color("#9a9894"),
	Color("#bf8a56"), Color("#85573a"), Color("#d44b3a"), Color("#e9b23e"),
	Color("#4378a6"), Color("#f1eadb"), Color("#5a5450"), Color("#2a2523"),
]


static func color(index: int) -> Color:
	return COLORS[index]


## UV of the centre of palette cell `index`, for meshes that pick colours by UV.
static func uv(index: int) -> Vector2:
	var rows: int = COLORS.size() / COLUMNS
	return Vector2((index % COLUMNS + 0.5) / COLUMNS, (index / COLUMNS + 0.5) / rows)


static func build_image() -> Image:
	var rows: int = COLORS.size() / COLUMNS
	var image := Image.create(COLUMNS * CELL, rows * CELL, false, Image.FORMAT_RGB8)
	for i in COLORS.size():
		image.fill_rect(Rect2i((i % COLUMNS) * CELL, (i / COLUMNS) * CELL, CELL, CELL), COLORS[i])
	return image
