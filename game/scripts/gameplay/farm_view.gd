extends Node2D
## A tile occupies 64 world pixels. The farm is presented at 120/64 scale; mouse picking uses
## this same Node2D transform, not physical screen or window coordinates.

const Paint := preload("res://game/scripts/ui/farm_paint.gd")
const TILE := 64
const SIZE := Vector2i(3, 3)
const TOOL_KEYS := ["till", "plant", "water", "harvest"]

var skin: Paint
var selected := Vector2i.ZERO
var tiles: Dictionary = {}
var crops: Dictionary = {}
var mature := 0
var dry := 0
var wet := 0
var unprepared := 0
var prepared := 0
var _hover := Vector2i(-1, -1)
var _stages: Array = []
var _last_stage: int
var _effect := ""
var _effect_at := Vector2.ZERO
var _effect_age := 1.0
var _clock := 0.0


func set_farm(snapshot: Dictionary, rules: Dictionary) -> void:
	_stages = rules.crop.stage_ids
	_last_stage = rules.crop.growth_days
	tiles.clear()
	crops.clear()
	mature = 0
	dry = 0
	wet = 0
	unprepared = 0
	prepared = 0
	for crop: Dictionary in snapshot.farm.crops:
		crops[crop.instance_id] = crop
	for tile: Dictionary in snapshot.farm.tiles:
		tiles[tile.tile_id] = tile
		if not tile.unlocked:
			continue
		if tile.crop_instance_id == null:
			if tile.soil_state == "tilled":
				prepared += 1
			else:
				unprepared += 1
		elif crops[tile.crop_instance_id].growth_days == _last_stage:
			mature += 1
		elif tile.watered_today:
			wet += 1
		else:
			dry += 1
	queue_redraw()


func tile_key(cell: Vector2i) -> String:
	return "r%dc%d" % [cell.y, cell.x]


func cell_at(point: Vector2) -> Vector2i:
	var local := get_global_transform_with_canvas().affine_inverse() * point
	if not Rect2(Vector2.ZERO, Vector2(SIZE * TILE)).has_point(local):
		return Vector2i(-1, -1)
	return Vector2i(local.floor()) / TILE


func point_to(cell: Vector2i) -> void:
	if _hover != cell:
		_hover = cell
		queue_redraw()


func select_cell(cell: Vector2i) -> void:
	selected = cell.clamp(Vector2i.ZERO, SIZE - Vector2i.ONE)
	queue_redraw()


func feedback(tool: int) -> void:
	_effect_at = Vector2(selected * TILE) + Vector2(32, 22)
	_effect = "fx_" + TOOL_KEYS[tool]
	_effect_age = 0.0


func describe() -> String:
	var tile: Dictionary = tiles[tile_key(selected)]
	if not tile.unlocked:
		return "尚未扩建"
	if tile.crop_instance_id == null:
		return "已翻土，可播种" if tile.soil_state == "tilled" else "还没翻土"
	var growth: int = crops[tile.crop_instance_id].growth_days
	if growth == _last_stage:
		return "白萝卜成熟了！"
	var stage := "刚播种" if growth == 0 else "小苗"
	return stage + (" · 已浇水" if tile.watered_today else " · 待浇水")


func _process(delta: float) -> void:
	_clock += delta
	if _effect_age < 0.52 or mature > 0:
		_effect_age += delta
		queue_redraw()


func _draw() -> void:
	if skin == null or tiles.is_empty():
		return
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			var cell := Vector2i(x, y)
			_draw_tile(cell, tiles[tile_key(cell)])
	if _effect_age < 0.52:
		var t := _effect_age / 0.52
		var center := (_effect_at - Vector2(0, 15.0 * t)).round()
		var alpha := 1.0 - t * t
		skin.icon(self, _effect, Rect2(center - Vector2(13, 13), Vector2(26, 26)), Color(1, 1, 1, alpha))
		for i in range(5):
			var point := center + Vector2.from_angle(i * TAU / 5.0) * (9.0 + t * 15.0)
			skin.star(self, point.round(), Color(1, 0.98, 0.63, alpha), 1.5)


func _draw_tile(cell: Vector2i, tile: Dictionary) -> void:
	var r := Rect2(Vector2(cell * TILE), Vector2(TILE, TILE))
	var p := r.position
	var soil := "grass"
	if tile.unlocked:
		soil = "soil_watered" if tile.watered_today else "soil_" + str(tile.soil_state)
	if not skin.sprite(self, soil, r):
		var color: Color = {"grass": Color("819651"), "soil_untilled": Color("d8a35d"),
			"soil_tilled": Color("b06944"), "soil_watered": Color("714138")}[soil]
		skin.bevel(self, r.grow(-2), color)
	if not tile.unlocked:
		skin.sprite(self, "border", r)
		if not skin.sprite(self, "locked", r):
			skin.text(self, "未开垦", r, 10, Paint.CREAM, true)
	elif tile.crop_instance_id != null:
		var stage: int = crops[tile.crop_instance_id].growth_days
		var art := "radish_" + str(_stages[stage])
		if not skin.sprite(self, art, r):
			var label := "成熟" if stage == _last_stage else ("种子" if stage == 0 else "幼苗")
			skin.text(self, label, r, 11, Paint.CREAM, true)
		if tile.watered_today:
			_drop(p + Vector2(48, 9))
		elif stage == _last_stage:
			var blink := sin(_clock * 4.0 + cell.x + cell.y)
			skin.star(self, p + Vector2(51, 12), Color("fff589"), 2.6 + blink)
			skin.star(self, p + Vector2(13, 21), Color("fffeda"), 2.0 - blink * 0.5)
	if cell == _hover:
		skin.cut(self, r.grow(-3), Color("fff59a38"))
	if cell == selected and not skin.sprite(self, "selection", r):
		draw_rect(r.grow(-3), Paint.CREAM, false, 2.0)


func _drop(p: Vector2) -> void:
	for i in range(5):
		var half := mini(i + 1, 4)
		draw_rect(Rect2(p.x - half - 1, p.y + i * 2, half * 2 + 2, 3), Color("3a6170"))
	for i in range(4):
		var half := mini(i + 1, 3)
		draw_rect(Rect2(p.x - half, p.y + i * 2 + 1, half * 2, 2), Color("70dcea"))
	draw_rect(Rect2(p + Vector2(-2, 5), Vector2(2, 2)), Color.WHITE)
