extends Node2D

var ghost_id: int = 0
var _t: float = 0.0
var _base_y: float = 0.0
var _mood: String = "neutral"
var _solved: bool = false

func _ready() -> void:
	_t = randf() * TAU
	_base_y = position.y
	GameState.ghost_solved.connect(_on_solved)
	GameState.mood_changed.connect(_on_mood)

func _process(delta: float) -> void:
	if _solved: return
	var speed: float = 1.8
	var amp: float = 7.0
	match _mood:
		"angry":
			speed = 3.5
			amp = 14.0
			position.x = sin(_t * 1.8) * 6.0
		"sad":
			speed = 0.7
			amp = 3.5
		"happy":
			speed = 2.2
			amp = 9.0
		_:
			position.x = sin(_t * 0.6) * 2.5
	_t += delta * speed
	position.y = _base_y + sin(_t) * amp

func _on_solved(id: int) -> void:
	if id != ghost_id: return
	_solved = true
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position:y", _base_y - 240.0, 2.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "modulate:a", 0.0, 2.2)

func _on_mood(id: int, mood: String) -> void:
	if id == ghost_id:
		_mood = mood
