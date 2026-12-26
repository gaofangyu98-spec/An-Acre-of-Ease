extends RefCounted
## v0.2 geometry only. A plot's logical cell (column, row) never changes with the camera.

const TILE := 64
const MAP_SIZE := Vector2i(24, 16)
const WORLD_SIZE := MAP_SIZE * TILE
const SPAWN := Vector2i(8, 7)
const FIRST_PLOT := Vector2i(10, 7)
const COLUMNS := 3
const ROWS := 3
const NONE := Vector2i(-1, -1)
const REACH := 80.0


static func center(map_cell: Vector2i) -> Vector2:
	return Vector2(map_cell * TILE) + Vector2.ONE * (TILE * 0.5)


static func plot_cell(cell: Vector2i) -> Vector2i:
	return FIRST_PLOT + Vector2i(2 * cell.x, cell.y)


static func plot_center(cell: Vector2i) -> Vector2:
	return center(plot_cell(cell))


static func plot_at(point: Vector2) -> Vector2i:
	var relative := Vector2i((point / TILE).floor()) - FIRST_PLOT
	if relative.x < 0 or relative.x >= 2 * COLUMNS or relative.x % 2 != 0:
		return NONE
	if relative.y < 0 or relative.y >= ROWS:
		return NONE
	return Vector2i(relative.x >> 1, relative.y)


static func within_reach(origin: Vector2, cell: Vector2i) -> bool:
	return cell != NONE and origin.distance_squared_to(plot_center(cell)) <= REACH * REACH


static func nearest(origin: Vector2, facing: Vector2) -> Vector2i:
	# No tolerance: 80 px is in, any larger distance is out. Locked plots participate.
	var best := NONE
	var best_distance := REACH * REACH
	var best_rank := 3
	for y in ROWS:
		for x in COLUMNS:
			var cell := Vector2i(x, y)
			var offset := plot_center(cell) - origin
			var distance := offset.length_squared()
			if distance > best_distance:
				continue
			var rank := 1 - int(signf(offset.dot(facing)))
			# In the fixed 3x3 schema (row, column) is exactly lexical rNcM order.
			if distance == best_distance:
				if rank > best_rank:
					continue
				if rank == best_rank and Vector2i(y, x) >= Vector2i(best.y, best.x):
					continue
			best = cell
			best_distance = distance
			best_rank = rank
	return best
