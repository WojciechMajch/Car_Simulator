class_name IslandZones
extends RefCounted
## The four desert zones of the island. The names are historical: the island
## is desert everywhere, and the zones are its moods. DESERT is the golden sand
## and ochre of the west, STEPPE the bleached yellow flats in the middle, FOREST
## the terracotta badlands in the east and COAST the pale dune sea in the south.
##
## The zones decide colour and decoration, and where the dunes rise (see
## `IslandHeightfield._dune_height`). Borders are
## warped by low-frequency noise and blended over several hundred metres, so a
## zone change reads as a gradual shift rather than a line.

enum Zone { DESERT, STEPPE, FOREST, COAST }

## Western edge of the steppe: desert fades out between these x positions.
var desert_end: Vector2 = Vector2(-1900.0, -900.0)
## Eastern edge of the steppe: forest fades in between these x positions.
var forest_start: Vector2 = Vector2(900.0, 1900.0)
## Southern coast band: fades in between these z positions...
var coast_start: Vector2 = Vector2(450.0, 1050.0)
## ...but only east of here, so the south-western desert stays desert.
var coast_west_limit: Vector2 = Vector2(-1800.0, -1000.0)
## How far the borders wander, in metres.
var border_warp: float = 380.0

# Ground albedos per zone, as sRGB: a base colour and a second colour for the
# large soft patches.
var desert_colors: Array[Color] = [Color(0.88, 0.68, 0.45), Color(0.84, 0.6, 0.4)]
var steppe_colors: Array[Color] = [Color(0.88, 0.76, 0.5), Color(0.8, 0.66, 0.42)]
var forest_colors: Array[Color] = [Color(0.8, 0.52, 0.38), Color(0.7, 0.44, 0.33)]
var coast_colors: Array[Color] = [Color(0.94, 0.82, 0.62), Color(0.9, 0.74, 0.54)]

var _warp := FastNoiseLite.new()
var _patch := FastNoiseLite.new()


func _init(seed_value: int = 0) -> void:
	_warp.seed = seed_value + 7101
	_warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp.frequency = 1.0 / 1400.0
	_warp.fractal_octaves = 2

	_patch.seed = seed_value + 7202
	_patch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_patch.frequency = 1.0 / 260.0
	_patch.fractal_octaves = 3


## Weight of each zone at a point, as `(desert, steppe, forest, coast)`, summing
## to one.
func weights(x: float, z: float) -> Vector4:
	var wx := x + _warp.get_noise_2d(x, z) * border_warp
	var wz := z + _warp.get_noise_2d(z + 911.0, x - 377.0) * border_warp * 0.8

	var desert := 1.0 - smoothstep(desert_end.x, desert_end.y, wx)
	var forest := smoothstep(forest_start.x, forest_start.y, wx)
	var steppe := maxf(0.0, 1.0 - desert - forest)
	var coast := smoothstep(coast_start.x, coast_start.y, wz) * smoothstep(
		coast_west_limit.x, coast_west_limit.y, wx
	)
	var inland := 1.0 - coast

	return Vector4(desert * inland, steppe * inland, forest * inland, coast)


## The zone with the largest weight at a point.
func dominant(x: float, z: float) -> int:
	var w := weights(x, z)
	var best := Zone.DESERT
	var best_weight := w.x
	if w.y > best_weight:
		best = Zone.STEPPE
		best_weight = w.y
	if w.z > best_weight:
		best = Zone.FOREST
		best_weight = w.z
	if w.w > best_weight:
		best = Zone.COAST

	return best


## Ground colour of the open basin floor at a point, blended across zones.
func ground_color(x: float, z: float) -> Color:
	var w := weights(x, z)
	var t := smoothstep(-0.35, 0.45, _patch.get_noise_2d(x, z))

	var color := Color(0.0, 0.0, 0.0)
	color += desert_colors[0].lerp(desert_colors[1], t) * w.x
	color += steppe_colors[0].lerp(steppe_colors[1], t) * w.y
	color += forest_colors[0].lerp(forest_colors[1], t) * w.z
	color += coast_colors[0].lerp(coast_colors[1], t) * w.w
	color.a = 1.0

	return color
