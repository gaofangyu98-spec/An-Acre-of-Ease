extends "res://game/scripts/gameplay/farm_view.gd"
## Keep snapshot indexing, counts, descriptions and tool feedback from the original farm.
## World coordinates are used only for rendering, picking and proximity, never in a payload.

const Grid := preload("res://game/scripts/gameplay/world_grid.gd")
const UNTILLED := preload("res://assets/placeholders/v020/ph_farm_plot_untilled.png")
const TILLED := preload("res://assets/placeholders/v020/ph_farm_plot_tilled.png")
const WATERED := preload("res://assets/placeholders/v020/ph_farm_plot_watered.png")
const EDGE := preload("res://assets/placeholders/v020/ph_farm_plot_edge.png")
const SELECTION := preload("res://assets/placeholders/v020/ph_farm_plot_selection.png")
const RING := preload("res://assets/placeholders/v020/ph_farm_interact_ring.png")
const POINTER := preload("res://assets/placeholders/v020/ph_interact_near_field.png")


func _ready() -> void:
	selected = Grid.NONE


func cell_at(point: Vector2) -> Vector2i:
	return Grid.plot_at(get_global_transform_with_canvas().affine_inverse() * point)


func select_cell(cell: Vector2i) -> void:
	if cell != selected:
		selected = cell
		queue_redraw()


func feedback(tool: int) -> void:
	super.feedback(tool)
	_effect_at = Grid.plot_center(selected) + Vector2(0, -10)
	queue_redraw()


func _draw_tile(cell: Vector2i, tile: Dictionary) -> void:
	var corner := Grid.plot_center(cell) - Vector2(32, 32)
	var bounds := Rect2(corner, Vector2(64, 64))
	if not tile.unlocked:
		draw_texture(EDGE, corner)
		skin.sprite(self, "locked", bounds)
		return
	var soil := TILLED if tile.soil_state == "tilled" else UNTILLED
	draw_texture(WATERED if tile.watered_today else soil, corner)
	if tile.crop_instance_id == null:
		return
	var stage: int = crops[tile.crop_instance_id].growth_days
	if not skin.sprite(self, "radish_" + str(_stages[stage]), bounds):
		var label := "成熟" if stage == _last_stage else ("幼苗" if stage else "种子")
		skin.text(self, label, bounds, 14, Paint.CREAM, true)
	if tile.watered_today:
		_drop(corner + Vector2(51, 6))
	elif stage == _last_stage:
		skin.star(self, corner + Vector2(52, 13), Color("fff589"), 2.6 + sin(_clock * 4.0))


func _draw() -> void:
	super._draw()
	if selected == Grid.NONE or tiles.is_empty():
		return
	# Draw the ring after all nine plots so a later row can't cut it off.
	var center := Grid.plot_center(selected)
	draw_texture(RING, center - Vector2(48, 48))
	draw_texture(SELECTION, center - Vector2(32, 32))
	if selected.y == 0:
		draw_texture(POINTER, center - Vector2(16, 64))
