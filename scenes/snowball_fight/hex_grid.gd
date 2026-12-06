class_name HexGrid
extends Resource
## Pointy-top hex layout on a rectangular board.
## Cells are axial coordinates Vector2i(q, r) where r is the row.

const SQRT3 := sqrt(3.0)
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]

@export var columns := 8
@export var rows := 8
@export var hex_size := 1.0  ## center to corner


## Cell center in the board's local space.
func hex_to_local(hex: Vector2i) -> Vector3:
	return Vector3(
		SQRT3 * hex_size * (hex.x + hex.y * 0.5 - columns * 0.5 + 0.25),
		0.0,
		1.5 * hex_size * (hex.y - (rows - 1) * 0.5),
	)


func is_valid(hex: Vector2i) -> bool:
	return Rect2i(0, 0, columns, rows).has_point(Vector2i(hex.x + (hex.y >> 1), hex.y))


func all_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for r in rows:
		for c in columns:
			result.append(Vector2i(c - (r >> 1), r))
	return result


func neighbors(hex: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for d in DIRECTIONS:
		if is_valid(hex + d):
			result.append(hex + d)
	return result


func distance(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return (absi(d.x) + absi(d.y) + absi(d.x + d.y)) >> 1


## Every valid cell within `radius` steps of `center`, including the center.
func within(center: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for q in range(-radius, radius + 1):
		for r in range(maxi(-radius, -q - radius), mini(radius, -q + radius) + 1):
			var hex := center + Vector2i(q, r)
			if is_valid(hex):
				result.append(hex)
	return result


## The cell nearest to `to`. Ties are broken randomly. `cells` must not be empty.
func closest(cells: Array[Vector2i], to: Vector2i) -> Vector2i:
	var best := cells[0]
	var best_distance := 1 << 30
	var ties := 0
	for cell in cells:
		var d := distance(cell, to)
		if d < best_distance:
			best = cell
			best_distance = d
			ties = 1
		elif d == best_distance:
			ties += 1
			if randi() % ties == 0:
				best = cell
	return best
