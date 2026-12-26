extends CharacterBody2D
## Position is the circle center. Only the graphic is offset to the artist's boot pivot.

const Grid := preload("res://game/scripts/gameplay/world_grid.gd")
const SPEED := 160.0
const WALK_FPS := 8.0
const IDLE := {
	Vector2.RIGHT: preload("res://assets/placeholders/v020/ph_player_idle_right.png"),
	Vector2.LEFT: preload("res://assets/placeholders/v020/ph_player_idle_left.png"),
	Vector2.UP: preload("res://assets/placeholders/v020/ph_player_idle_up.png"),
	Vector2.DOWN: preload("res://assets/placeholders/v020/ph_player_idle_down.png"),
}
const WALK := {
	Vector2.RIGHT: preload("res://assets/placeholders/v020/ph_player_walk_right.png"),
	Vector2.LEFT: preload("res://assets/placeholders/v020/ph_player_walk_left.png"),
	Vector2.UP: preload("res://assets/placeholders/v020/ph_player_walk_up.png"),
	Vector2.DOWN: preload("res://assets/placeholders/v020/ph_player_walk_down.png"),
}

@onready var sprite: Sprite2D = $Sprite2D
@onready var camera: Camera2D = $Camera2D
var facing := Vector2.RIGHT
var _stride := 0.0


func _ready() -> void:
	position = Grid.center(Grid.SPAWN)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = Grid.WORLD_SIZE.x
	camera.limit_bottom = Grid.WORLD_SIZE.y
	camera.force_update_scroll()
	stop()


func turn(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	if absf(direction.x) >= absf(direction.y):
		facing = Vector2(signf(direction.x), 0)
	else:
		facing = Vector2(0, signf(direction.y))


func step(direction: Vector2, delta: float) -> void:
	if direction == Vector2.ZERO:
		stop()
		return
	turn(direction)
	velocity = direction.normalized() * SPEED
	move_and_slide()
	if get_position_delta().length_squared() < 0.0001:
		stop()
		return
	_stride = fmod(_stride + WALK_FPS * delta, 4.0)
	sprite.texture = WALK[facing]
	sprite.region_rect = Rect2(64 * int(_stride), 0, 64, 64)


func stop() -> void:
	velocity = Vector2.ZERO
	_stride = 0.0
	sprite.texture = IDLE[facing]
	sprite.region_rect = Rect2(0, 0, 64, 64)
