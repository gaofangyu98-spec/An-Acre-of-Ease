extends StaticBody2D
## Ground and static blockers share world_grid. Dirt paths are paint, never obstacles.

const Grid := preload("res://game/scripts/gameplay/world_grid.gd")
const GRASS := preload("res://assets/placeholders/v020/ph_map_ground_grass_a.png")
const FLOWERS := preload("res://assets/placeholders/v020/ph_map_ground_grass_b.png")
const H_PATH := preload("res://assets/placeholders/v020/ph_map_path_straight_h.png")
const V_PATH := preload("res://assets/placeholders/v020/ph_map_path_straight_v.png")
const TURN := preload("res://assets/placeholders/v020/ph_map_path_corner.png")
const END := preload("res://assets/placeholders/v020/ph_map_path_end.png")
const H_FENCE := preload("res://assets/placeholders/v020/ph_map_boundary_fence_h.png")
const V_FENCE := preload("res://assets/placeholders/v020/ph_map_boundary_fence_v.png")
const CORNER := preload("res://assets/placeholders/v020/ph_map_boundary_fence_corner.png")


func _ready() -> void:
	var w := Grid.MAP_SIZE.x
	var h := Grid.MAP_SIZE.y
	_block("North", Rect2i(0, 0, w, 1))
	_block("South", Rect2i(0, h - 1, w, 1))
	_block("West", Rect2i(0, 1, 1, h - 2))
	_block("East", Rect2i(w - 1, 1, 1, h - 2))
	for y in Grid.ROWS:
		for x in Grid.COLUMNS:
			var cell := Grid.plot_cell(Vector2i(x, y))
			_block("Plot_r%dc%d" % [y, x], Rect2i(cell, Vector2i.ONE))


func _block(label: String, area: Rect2i) -> void:
	var rect := RectangleShape2D.new()
	rect.size = Vector2(area.size * Grid.TILE)
	var collider := CollisionShape2D.new()
	collider.name = label
	collider.shape = rect
	collider.position = Vector2(area.position * Grid.TILE) + rect.size * 0.5
	add_child(collider)


func _draw() -> void:
	# Static CanvasItem commands: no map rebuild during movement or crop updates.
	var right := Grid.MAP_SIZE.x - 1
	var bottom := Grid.MAP_SIZE.y - 1
	for y in Grid.MAP_SIZE.y:
		for x in Grid.MAP_SIZE.x:
			var variant := hash(Vector2i(x, y))
			_stamp(FLOWERS if variant % 5 == 0 else GRASS, x, y, variant % 4)
	_fences(right, bottom)
	_paths()


func _fences(right: int, bottom: int) -> void:
	_stamp(CORNER, 0, 0)
	_stamp(CORNER, right, 0, 1)
	_stamp(CORNER, right, bottom, 2)
	_stamp(CORNER, 0, bottom, 3)
	for x in range(1, right):
		_stamp(H_FENCE, x, 0)
		_stamp(H_FENCE, x, bottom)
	for y in range(1, bottom):
		_stamp(V_FENCE, 0, y)
		_stamp(V_FENCE, right, y)


func _paths() -> void:
	var left := Grid.FIRST_PLOT.x - 1
	var top := Grid.FIRST_PLOT.y - 1
	var right := left + 2 * Grid.COLUMNS
	var bottom := top + Grid.ROWS + 1
	# The spawn path joins the west aisle. END faces north before rotation.
	_stamp(END, Grid.SPAWN.x - 2, Grid.SPAWN.y, 1)
	for x in range(Grid.SPAWN.x - 1, left):
		_stamp(H_PATH, x, Grid.SPAWN.y)
	_stamp(END, left, Grid.SPAWN.y, 3)
	for x in range(left, right + 1, 2):
		for y in range(top + 1, bottom):
			_stamp(V_PATH, x, y)
		if x != left and x != right:
			_stamp(END, x, top, 2)
			_stamp(END, x, bottom)
	for x in range(left + 1, right):
		_stamp(H_PATH, x, top)
		_stamp(H_PATH, x, bottom)
	_stamp(TURN, left, top)
	_stamp(TURN, right, top, 1)
	_stamp(TURN, right, bottom, 2)
	_stamp(TURN, left, bottom, 3)


func _stamp(image: Texture2D, x: int, y: int, quarter_turns: int = 0) -> void:
	draw_set_transform(Grid.center(Vector2i(x, y)), quarter_turns * PI * 0.5)
	draw_texture(image, -Vector2.ONE * (Grid.TILE * 0.5))
