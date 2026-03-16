extends CanvasLayer

# Shows ghost's casebook entry before the word puzzle
# Flow: CasebookPreview -> ScramblePuzzle -> GhostPanel

var _ghost_id: int = -1
var _ready_to_proceed: bool = false

func _ready() -> void:
	add_to_group("casebook_preview")
	visible = false

func show_preview(ghost_id: int) -> void:
	if ghost_id < 0 or ghost_id >= GameState.ghosts.size(): return
	_ghost_id = ghost_id
	_ready_to_proceed = false
	visible = true
	get_tree().call_group("player", "lock")

	var g: Dictionary = GameState.ghosts[ghost_id]
	var frak: FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf") as FontFile
	var elite: FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf") as FontFile

	# Clear previous children except script node
	for child in get_children():
		child.queue_free()
	await get_tree().process_frame

	# Dark background
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.04, 0.96)
	bg.size = Vector2(1152, 648)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Header
	var header := Label.new()
	header.text = "📖  CASEBOOK ENTRY"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.size = Vector2(1152, 40)
	header.position = Vector2(0, 60)
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45))
	if elite: header.add_theme_font_override("font", elite)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)

	# Ghost name + emoji
	var name_lbl := Label.new()
	name_lbl.text = g.get("emoji", "👻") + "  " + g["name"]
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.size = Vector2(1152, 60)
	name_lbl.position = Vector2(0, 110)
	name_lbl.add_theme_font_size_override("font_size", 28)
	name_lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	if frak: name_lbl.add_theme_font_override("font", frak)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_lbl)

	# Divider
	var div := ColorRect.new()
	div.color = Color(0.3, 0.3, 0.3, 0.8)
	div.size = Vector2(500, 1)
	div.position = Vector2(326, 178)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(div)

	# Title
	var title_lbl := Label.new()
	title_lbl.text = g["title"]
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.size = Vector2(1152, 30)
	title_lbl.position = Vector2(0, 188)
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
	if elite: title_lbl.add_theme_font_override("font", elite)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_lbl)

	# Journal clue — the actual casebook note
	var clue_lbl := Label.new()
	clue_lbl.text = g["journal_clue"]
	clue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clue_lbl.size = Vector2(700, 100)
	clue_lbl.position = Vector2(226, 240)
	clue_lbl.add_theme_font_size_override("font_size", 15)
	clue_lbl.add_theme_color_override("font_color", Color(0.82, 0.82, 0.80))
	if elite: clue_lbl.add_theme_font_override("font", elite)
	clue_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clue_lbl)

	# Hint line
	var hint_lbl := Label.new()
	hint_lbl.text = "— " + g["clue"] + " —"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.size = Vector2(700, 60)
	hint_lbl.position = Vector2(226, 355)
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45))
	if elite: hint_lbl.add_theme_font_override("font", elite)
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_lbl)

	# Proceed button
	var proceed_btn := Button.new()
	proceed_btn.text = "⚰  Begin the Puzzle  ⚰"
	proceed_btn.position = Vector2(376, 460)
	proceed_btn.size = Vector2(400, 48)
	proceed_btn.add_theme_font_size_override("font_size", 16)
	proceed_btn.pressed.connect(_on_proceed)
	add_child(proceed_btn)

	# Show immediately — CanvasLayer has no modulate property
	_ready_to_proceed = true

func _on_proceed() -> void:
	if not _ready_to_proceed: return
	_ready_to_proceed = false
	visible = false
	# Now show the scramble puzzle
	get_tree().call_group("scramble_panel", "show_puzzle", _ghost_id)
