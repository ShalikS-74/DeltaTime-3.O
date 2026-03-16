extends Area2D

var ghost_id: int = 0
var _glow: ColorRect = null
var _solved : bool = false

func _ready() -> void:
	input_pickable = true
	monitoring     = true
	collision_layer = 1
	collision_mask  = 1
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	GameState.ghost_solved.connect(_on_ghost_solved)
	_build_glow()

func _build_glow() -> void:
	if ghost_id >= GameState.ghosts.size(): return
	_glow = ColorRect.new()
	_glow.color      = Color(0.75, 0.75, 0.80, 0.35)
	_glow.size       = Vector2(120, 180)
	_glow.position   = Vector2(-60, -150)
	_glow.modulate.a = 0.0
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow)
	move_child(_glow, 0)

func _on_enter() -> void:
	if _solved: return
	AudioManager.play_hover()
	if _glow: create_tween().tween_property(_glow, "modulate:a", 1.0, 0.2)

func _on_exit() -> void:
	if _glow: create_tween().tween_property(_glow, "modulate:a", 0.0, 0.3)

func _input_event(_vp: Viewport, event: InputEvent, _shape: int) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _solved: return
	# Block locked chapters — ghost not yet available
	var chapter_of_ghost : int = ghost_id / 3
	if chapter_of_ghost > GameState.current_chapter: return
	# Night 1 unlock chain: Harwick locked until Pemberton solved
	if ghost_id == 1 and not GameState.solved[0]:
		get_tree().call_group("graveyard", "show_locked_hint", "⚰  The butler's grave is silent. Speak with Lord Pemberton first.")
		return
	# Clara locked until Harwick solved AND letter assembled
	if ghost_id == 2 and not GameState.solved[1]:
		get_tree().call_group("graveyard", "show_locked_hint", "🕯  Clara's grave offers nothing. Find Harwick's truth first.")
		return
	if ghost_id == 2 and not GameState.letter_assembled:
		get_tree().call_group("graveyard", "show_locked_hint", "📜  The letter is incomplete. Find the missing piece before facing Clara.")
		return
	AudioManager.play_open()
	# Track speaking — used for context-aware dialogue
	if ghost_id == 0: GameState.mark_pemberton_spoken()
	if ghost_id == 1: GameState.mark_harwick_spoken()
	# Auto-crack Clara if both others are solved when she is opened
	if ghost_id == 2 and GameState.solved[0] and GameState.solved[1]:
		GameState.clara_denial = false
	# Investigator skips everything (avatar 0)
	if GameState.player_avatar == 0:
		GameState.open_ghost(ghost_id)
	elif GameState.puzzle_solved[ghost_id]:
		# Puzzle already done — go straight to ghost panel
		GameState.open_ghost(ghost_id)
	else:
		# First visit or clue not yet picked up: show casebook then puzzle
		get_tree().call_group("casebook_preview", "show_preview", ghost_id)

func _on_ghost_solved(id: int) -> void:
	if id != ghost_id: return
	_solved = true
	# Hide hover glow when solved — grave goes quiet
	if _glow:
		create_tween().tween_property(_glow, "modulate:a", 0.0, 0.6)
