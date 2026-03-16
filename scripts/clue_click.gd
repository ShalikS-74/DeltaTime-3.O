extends Area2D

# Clue scroll — collected by walking through OR clicking
var clue_id: int = 0
var _collected : bool = false

func _ready() -> void:
	input_pickable = true
	monitoring     = true
	collision_layer = 1
	collision_mask  = 1
	mouse_entered.connect(_on_mouse_enter)
	mouse_exited.connect(_on_mouse_exit)
	# Auto-collect when player walks through
	area_entered.connect(_on_area_entered)

func _on_mouse_enter() -> void:
	if _collected: return
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)

func _on_mouse_exit() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _on_area_entered(area: Area2D) -> void:
	# Only collect if the overlapping area belongs to the player group
	if _collected: return
	if not area.get_parent().is_in_group("player"): return
	_collect()

func _input_event(_vp: Viewport, event: InputEvent, _shape: int) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _collected: return
	_collect()

func _collect() -> void:
	if _collected: return
	if clue_id < 0 or clue_id >= GameState.ghosts.size(): return
	if GameState.clues_found[clue_id]: return
	_collected = true
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	AudioManager.play("clue")
	GameState.find_clue(clue_id)
	get_tree().call_group("graveyard", "show_locked_hint", "📜  " + GameState.ghosts[clue_id]["clue_item"])
	# Fade out smoothly instead of hard hide
	var tw : Tween = get_tree().create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): input_pickable = false)
