extends RefCounted
## One shared set of pixel images and local fonts. No runtime network/filesystem fallback.

const INK := Color("493323")
const EDGE := Color("573521")
const BROWN := Color("895033")
const PAPER := Color("fff0ce")
const CREAM := Color("fff9dc")
const GOLD := Color("ffcd65")
const GREEN := Color("376046")
const FADED := Color("886747")
const RED := Color("a4462c")
const TILES := ["grass", "border", "soil_untilled", "soil_tilled", "soil_watered",
	"selection", "locked", "radish_stage_00", "radish_stage_01", "radish_stage_02"]
const ICONS := ["tool_till", "tool_plant", "tool_water", "tool_harvest", "fx_till", "fx_plant",
	"fx_water", "fx_harvest", "coin", "seed", "radish", "order", "expansion", "shop", "day"]
const GLYPHS := {"coin": "金", "seed": "种", "radish": "菜", "day": "日", "shop": "铺", "order": "单",
	"expansion": "田", "tool_till": "锄", "tool_plant": "种", "tool_water": "水", "tool_harvest": "收",
	"fx_till": "锄", "fx_plant": "种", "fx_water": "水", "fx_harvest": "收"}

var _textures := {}
var _font := SystemFont.new()
var _bold := SystemFont.new()


func _init() -> void:
	for face: SystemFont in [_font, _bold]:
		face.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "DengXian", "SimHei", "Noto Sans CJK SC", "WenQuanYi Micro Hei"])
		face.allow_system_fallback = true
	_bold.font_weight = 700
	for id: String in ["scene"] + TILES + ICONS:
		var path := "res://assets/placeholders/ph_%s.png" % id
		if ResourceLoader.exists(path, "Texture2D"):
			var image := ResourceLoader.load(path, "Texture2D") as Texture2D
			if image != null:
				_textures[id] = image


func sprite(canvas: CanvasItem, id: String, r: Rect2, tint: Color = Color.WHITE) -> bool:
	if not _textures.has(id):
		return false
	canvas.draw_texture_rect(_textures[id], r, false, tint)
	return true


func icon(canvas: CanvasItem, id: String, r: Rect2, tint: Color = Color.WHITE) -> void:
	if not sprite(canvas, id, r, tint):
		cut(canvas, r.grow(-3), GOLD, 4)
		text(canvas, GLYPHS.get(id, "·"), r, 16, INK, true)


# All text is measured against the live Windows fallback font, including upper-limit balances.
func text(canvas: CanvasItem, value: String, r: Rect2, px: int, color: Color = INK,
		bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var face := _bold if bold else _font
	var width := face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if width > r.size.x:
		px = maxi(10, floori(px * r.size.x / width))
	var baseline := roundf(r.get_center().y + (face.get_ascent(px) - face.get_descent(px)) * 0.5)
	canvas.draw_string(face, Vector2(r.position.x, baseline), value, align, r.size.x, px, color)


func cut(canvas: CanvasItem, r: Rect2, color: Color, notch: int = 4) -> void:
	# Stepped corners stay aligned with the 2-pixel background grid. No overlapping alpha.
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	canvas.draw_rect(Rect2(x + notch, y, w - 2 * notch, 2), color)
	canvas.draw_rect(Rect2(x + 2, y + 2, w - 4, 2), color)
	canvas.draw_rect(Rect2(x, y + 4, w, h - 8), color)
	canvas.draw_rect(Rect2(x + 2, y + h - 4, w - 4, 2), color)
	canvas.draw_rect(Rect2(x + notch, y + h - 2, w - 2 * notch, 2), color)


func bevel(canvas: CanvasItem, r: Rect2, fill: Color, edge: Color = EDGE, depth: int = 3) -> void:
	var base := r
	base.position.y += depth
	cut(canvas, base, edge.darkened(0.18), 6)
	cut(canvas, r, edge, 6)
	cut(canvas, r.grow(-2), fill, 5)
	canvas.draw_rect(Rect2(r.position.x + 6, r.position.y + 2, r.size.x - 12, 2), fill.lightened(0.4))
	canvas.draw_rect(Rect2(r.position.x + 5, r.end.y - 5, r.size.x - 10, 3), fill.darkened(0.15))


func timber(canvas: CanvasItem, r: Rect2) -> void:
	cut(canvas, Rect2(r.position + Vector2(2, 6), r.size), Color("2a1b1a66"), 9)
	bevel(canvas, r, Color("bc7343"), Color("523323"), 4)
	cut(canvas, r.grow(-5), Color("8e4e31"), 5)
	for i in range(6):
		var p := Vector2(r.position.x + 8 + (i * 37) % maxi(1, int(r.size.x) - 45), r.position.y + 7 + i * 4)
		canvas.draw_rect(Rect2(p, Vector2(8 + i * 3, 2)), Color("a96639"))


func paper(canvas: CanvasItem, r: Rect2) -> void:
	timber(canvas, r)
	var page := r.grow(-9)
	bevel(canvas, page, Color("edc58a"), Color("673e25"), 2)
	page.position.y -= 3
	cut(canvas, page.grow(-2), PAPER, 6)
	var fold := page.end
	for i in range(6):
		canvas.draw_rect(Rect2(fold.x - 16 + i * 2, fold.y - 4 - i * 2, 14 - i * 2, 2), Color("e8bd7b"))


func seam(canvas: CanvasItem, x: int, y: int, w: int) -> void:
	for dx in range(x, x + w, 8):
		canvas.draw_rect(Rect2(dx, y, 4, 2), Color("d9af72"))


func star(canvas: CanvasItem, center: Vector2, tint: Color, scale_px: float = 2.0) -> void:
	var span := Vector2(scale_px, 3.0 * scale_px)
	canvas.draw_rect(Rect2(center - span / 2.0, span), tint)
	canvas.draw_rect(Rect2(center - Vector2(span.y, span.x) / 2.0, Vector2(span.y, span.x)), tint)
