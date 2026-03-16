extends Node2D

const SPEED    := 200.0
const GROUND_Y := 500.0
const SCALE    := 2.5   # 24px * 2.5 = 60px — consistent pixel size
const ACCEL    := 12.0
const DECEL    := 16.0

var _vel_x      := 0.0
var _facing     := 1
var _walk_t     := 0.0
var _walk_frame := 0
var _idle_tex   : Texture2D = null
var _walk_tex   : Array[Texture2D] = []
var _sprite     : Sprite2D = null
var _is_locked  := false
var _step_t     := 0.0
var _near_grave := -1
var _near_clue  := -1

func _ready() -> void:
	add_to_group("player")
	_idle_tex = load("res://assets/sprites/player/idle.png")
	var w1: Texture2D = load("res://assets/sprites/player/walk1.png")
	var w2: Texture2D = load("res://assets/sprites/player/walk2.png")
	if w1: _walk_tex.append(w1)
	if w2: _walk_tex.append(w2)

	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.texture = _idle_tex if _idle_tex else null
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	if not _idle_tex:
		var body := ColorRect.new()
		body.size = Vector2(14, 24); body.position = Vector2(-7, -24)
		body.color = Color(0.85, 0.82, 0.75)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(body)
		var head := ColorRect.new()
		head.size = Vector2(12, 12); head.position = Vector2(-6, -38)
		head.color = Color(0.88, 0.78, 0.65)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(head)
	# ── Pickup hitbox: Area2D so clue scrolls detect walk-through ──────
	var pickup_area := Area2D.new()
	pickup_area.collision_layer = 3   # layers 1+2: clue scrolls + gate triggers
	pickup_area.collision_mask  = 3
	pickup_area.monitoring      = true
	pickup_area.monitorable     = true
	var pickup_col := CollisionShape2D.new()
	var pickup_box := RectangleShape2D.new()
	pickup_box.size = Vector2(28, 40)
	pickup_col.shape = pickup_box
	pickup_col.position = Vector2(0, -20)
	pickup_area.add_child(pickup_col)
	add_child(pickup_area)

func lock() -> void:
	_is_locked = true
	_vel_x = 0.0

func unlock() -> void:
	_is_locked = false

func _process(delta: float) -> void:
	if _is_locked:
		_vel_x = move_toward(_vel_x, 0.0, DECEL * SPEED * delta)
		AudioManager.stop_walk_sound()
		if _sprite and _idle_tex:
			_sprite.texture = _idle_tex
		return

	var dir := 0
	if Input.is_key_pressed(KEY_LEFT)  or Input.is_key_pressed(KEY_A): dir = -1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): dir = 1

	if dir != 0:
		_vel_x = move_toward(_vel_x, dir * SPEED, ACCEL * SPEED * delta)
		_facing = dir
		if _sprite: _sprite.flip_h = _facing == -1
		_walk_t += delta * 10.0
		if _walk_t >= 1.0:
			_walk_t -= 1.0
			_walk_frame = (_walk_frame + 1) % max(_walk_tex.size(), 1)
		if _sprite and _walk_tex.size() > 0:
			_sprite.texture = _walk_tex[_walk_frame]
		# Start looping leaf walk sound
		AudioManager.start_walk_sound()
	else:
		_vel_x = move_toward(_vel_x, 0.0, DECEL * SPEED * delta)
		_walk_t = 0.0
		AudioManager.stop_walk_sound()
		if _sprite and _idle_tex:
			_sprite.texture = _idle_tex

	position.x = clamp(position.x + _vel_x * delta, 80, 3100)

func set_near_grave(id: int) -> void: _near_grave = id
func set_near_clue(id: int) -> void:  _near_clue = id
func get_near_grave() -> int: return _near_grave
func get_near_clue() -> int: return _near_clue
