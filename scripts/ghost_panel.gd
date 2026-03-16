extends CanvasLayer

var _current_id: int = -1
var _dialogue_index: int = 0
var _showing_journal: bool = false

@onready var panel: Panel = $Panel
@onready var ghost_name: Label = $Panel/NameBar/GhostName
@onready var ghost_title: Label = $Panel/NameBar/GhostTitle
@onready var mood_label: Label = $Panel/NameBar/MoodLabel
@onready var dialogue_label: Label = $Panel/DialogueBox/Dialogue
@onready var clue_label: Label = $Panel/DialogueBox/Clue
@onready var tile_container: HBoxContainer = $Panel/TileSection/TileContainer
@onready var engrave_btn: Button = $Panel/ActionBar/EngraveBtn
@onready var next_btn: Button = $Panel/ActionBar/NextBtn
@onready var journal_btn: Button = $Panel/ActionBar/JournalBtn
@onready var close_btn: Button = $Panel/ActionBar/CloseBtn
@onready var reaction_label: Label = $Panel/ReactionBar/Reaction
@onready var journal_panel: Panel = $JournalPanel
@onready var journal_text: Label = $JournalPanel/JournalText
@onready var journal_close: Button = $JournalPanel/CloseJournal
@onready var progress_label: Label = $Panel/NameBar/ProgressLabel

func _ready() -> void:
	add_to_group("ghost_panel")
	visible = false
	journal_panel.visible = false
	engrave_btn.pressed.connect(_on_engrave)
	next_btn.pressed.connect(_on_next_dialogue)
	journal_btn.pressed.connect(_toggle_journal)
	close_btn.pressed.connect(_close_panel)
	journal_close.pressed.connect(_toggle_journal)
	GameState.ghost_opened.connect(show_ghost)
	GameState.mood_changed.connect(_on_mood_changed)
	GameState.journal_updated.connect(_refresh_journal)

	await get_tree().process_frame
	var scramble: Node = get_tree().get_first_node_in_group("scramble_panel")
	if scramble:
		scramble.connect("solved",  func(): _on_scramble_done())
	var elite: FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf") as FontFile
	if elite:
		for node in [ghost_name, ghost_title, mood_label, dialogue_label,
				clue_label, reaction_label, journal_text, progress_label]:
			if node:
				node.add_theme_font_override("font", elite)

func _on_scramble_done() -> void:
	pass  # ghost_panel opens automatically via ghost_opened signal from ScramblePuzzle

func show_ghost(id: int) -> void:
	if id < 0 or id >= GameState.ghosts.size(): return
	AudioManager.play_open()
	var _g_col: Color = GameState.ghosts[id]["color"] as Color
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.03, 0.98)
	style.border_color = Color(0.85, 0.85, 0.88, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	_current_id = id
	_dialogue_index = 0
	_showing_journal = false
	journal_panel.visible = false
	var g: Dictionary = GameState.ghosts[id]
	var emoji: String = g.get("emoji", "👻")
	ghost_name.text  = emoji + "  " + g["name"]
	ghost_title.text = g["title"]
	_update_progress()
	_show_dialogue(id, 0)
	# Set clue label — mood display runs AFTER so Witch's emotion overwrites it correctly
	clue_label.text = "📜  " + g["clue"]
	# Night 1: override clue label for denial/known state
	if id == 2 and GameState.clara_denial:
		clue_label.text = "📜  She says she has nothing to hide. Is that true?"
	# Now apply mood — Witch sees emotional state instead of neutral clue
	_update_mood_display(id)
	reaction_label.text = ""
	engrave_btn.disabled = true
	GameState.selected_tile = ""
	_build_tiles(id)
	visible = true

func _show_dialogue(id: int, idx: int) -> void:
	if id < 0 or id >= GameState.ghosts.size(): return
	var g: Dictionary = GameState.ghosts[id]
	var lines: Array
	if id == 1:
		lines = GameState.get_harwick_dialogue()
	elif id == 2:
		if GameState.clara_denial:
			lines = g.get("dialogue_denial", g["dialogue"])
		else:
			lines = GameState.get_clara_dialogue()
	else:
		lines = g["dialogue"]
	if lines.is_empty(): return
	var txt: String = lines[idx % lines.size()]
	if dialogue_label.has_method("type_text"):
		dialogue_label.type_text(txt)
	else:
		dialogue_label.text = txt

func _on_next_dialogue() -> void:
	if _current_id < 0: return
	if dialogue_label.has_method("is_typing") and dialogue_label.is_typing():
		if dialogue_label.has_method("skip"): dialogue_label.skip()
		return
	var g: Dictionary = GameState.ghosts[_current_id]
	var prev_index : int = _dialogue_index
	_dialogue_index = (_dialogue_index + 1) % (g["dialogue"] as Array).size()
	# Add restlessness when looping (asking for more after seeing all lines)
	if _dialogue_index <= prev_index:
		GameState.add_restlessness(GameState.REST_PER_NEXT)
	_show_dialogue(_current_id, _dialogue_index)

func _build_tiles(id: int) -> void:
	for c in tile_container.get_children(): c.queue_free()
	if id < 0 or id >= GameState.ghosts.size(): return
	var g: Dictionary = GameState.ghosts[id]
	var tile_list: Array
	if id == 2:
		tile_list = GameState.get_clara_tiles()
	else:
		tile_list = g["tiles"]
	for tile in tile_list:
		var b := Button.new()
		b.text = tile
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func(): _pick(tile))
		tile_container.add_child(b)

func _pick(tile: String) -> void:
	AudioManager.play_select()
	GameState.selected_tile = tile
	engrave_btn.disabled = false
	reaction_label.text = ""
	for b in tile_container.get_children():
		if b is Button:
			b.modulate = Color(1.0, 0.9, 0.3) if b.text == tile else Color(1, 1, 1)

func _on_engrave() -> void:
	var id: int = _current_id
	if id < 0 or id >= GameState.ghosts.size(): return
	if GameState.selected_tile.is_empty(): return
	var g: Dictionary = GameState.ghosts[id]
	# Night 1 gate: deduction board must be answered first
	if id <= 2 and not GameState.deduction_answered:
		_show_deduction_board()
		return
	# Clara denial: wrong answer on denial tiles cracks her open
	if id == 2 and GameState.clara_denial:
		# Check if they picked a denial tile — it's always "wrong" in denial phase
		var denial_tiles : Array = g.get("tiles_denial", [])
		if GameState.selected_tile in denial_tiles:
			reaction_label.text = "Clara watches you carefully.\n'Interesting choice. But you know that's not the truth, don't you.'"
			GameState.add_restlessness(GameState.REST_PER_WRONG)
			GameState.selected_tile = ""
			engrave_btn.disabled = true
			for b in tile_container.get_children():
				if b is Button: b.modulate = Color(1, 1, 1)
			_flash_panel(Color(1.0, 0.15, 0.1, 0.35))
			await get_tree().create_timer(1.4).timeout
			if visible:
				# Crack Clara — switch to truth tiles
				GameState.try_crack_clara()
				clue_label.text = "📜  " + g["clue"]
				_build_tiles(id)
				reaction_label.text = "...Fine. You want the truth? Here it is."
				_dialogue_index = 0
				_show_dialogue(id, 0)
			return
	if GameState.selected_tile == g["answer"]:
		reaction_label.text = g["right"]
		engrave_btn.disabled = true
		next_btn.disabled = true
		AudioManager.play_solve()
		GameState.solve_ghost(id)
		_flash_panel(Color(0.2, 1.0, 0.5, 0.35))
		await get_tree().create_timer(3.0).timeout
		visible = false
		next_btn.disabled = false
		get_tree().call_group("player", "unlock")
	else:
		AudioManager.play_wrong()
		GameState.register_wrong(id)
		GameState.add_restlessness(GameState.REST_PER_WRONG)
		reaction_label.text = g["wrong"]
		GameState.selected_tile = ""
		engrave_btn.disabled = true
		for b in tile_container.get_children():
			if b is Button: b.modulate = Color(1, 1, 1)
		_update_mood_display(id)
		_flash_panel(Color(1.0, 0.15, 0.1, 0.35))
		await get_tree().create_timer(1.2).timeout
		if visible:
			engrave_btn.disabled = false

func _update_mood_display(id: int) -> void:
	if id < 0 or id >= GameState.ghosts.size(): return
	var mood: String = GameState.ghost_mood[id]
	var g: Dictionary = GameState.ghosts[id]
	match mood:
		"neutral": mood_label.text = "😐  Restless"
		"angry":   mood_label.text = "😤  Furious"
		"sad":     mood_label.text = "😢  Sorrowful"
		"happy":   mood_label.text = "✨  At Peace"
	if mood != "neutral":
		var mood_dict: Dictionary = g["mood_dialogue"]
		var mood_txt: String = mood_dict.get(mood, "")
		if mood_txt != "": clue_label.text = "💬  " + mood_txt

func _on_mood_changed(id: int, _mood: String) -> void:
	if id == _current_id: _update_mood_display(id)

func _update_progress() -> void:
	var count: int = GameState.get_solved_count()
	progress_label.text = str(count) + " / 9 at rest"

func _toggle_journal() -> void:
	_showing_journal = not _showing_journal
	journal_panel.visible = _showing_journal
	if _showing_journal: _refresh_journal("")

func _refresh_journal(_entry: String) -> void:
	if _current_id < 0 or _current_id >= GameState.ghosts.size(): return
	var g: Dictionary = GameState.ghosts[_current_id]
	var txt: String = "── CASEBOOK ──\n\n"
	txt += g.get("emoji","👻") + "  " + g["name"] + "\n"
	txt += "─────────────\n"
	txt += g["journal_clue"] + "\n\n"
	# Scribe: show all pre-filled notes across every ghost
	if GameState.player_avatar == 2:
		txt += "── ALL NOTES (Scribe) ──\n"
		for i in GameState.ghosts.size():
			var gi : Dictionary = GameState.ghosts[i]
			var star : String = "✓ " if GameState.solved[i] else "• "
			txt += star + gi.get("emoji","👻") + " " + gi["name"] + ":\n  " + gi["journal_clue"] + "\n"
		txt += "\n"
	if GameState.journal_entries.size() > 0:
		txt += "── RESOLVED ──\n"
		for e in GameState.journal_entries:
			txt += "• " + e + "\n"
	journal_text.text = txt

func _close_panel() -> void:
	visible = false
	journal_panel.visible = false
	_current_id = -1
	get_tree().call_group("player", "unlock")

func hide_panel() -> void:
	visible = false
	journal_panel.visible = false

func force_close_if(id: int) -> void:
	if _current_id == id and visible:
		visible = false
		journal_panel.visible = false
		_current_id = -1
		get_tree().call_group("player", "unlock")

func _flash_panel(col: Color) -> void:
	var flash := ColorRect.new()
	flash.color = col
	flash.size = Vector2(1152, 648)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var tw: Tween = create_tween()
	tw.tween_property(flash, "modulate:a", 0.0, 0.6)
	tw.tween_callback(flash.queue_free)


func _show_deduction_board() -> void:
	# Block engraving until player correctly identifies the murderer
	var frak  : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf") as FontFile
	var elite : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf") as FontFile

	# Build overlay on this CanvasLayer
	var ov := CanvasLayer.new()
	ov.layer = 20
	add_child(ov)

	# Dim background
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.88)
	bg.size  = Vector2(1152, 648)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(bg)

	# Panel
	var panel := ColorRect.new()
	panel.color    = Color(0.06, 0.04, 0.02, 0.97)
	panel.size     = Vector2(560, 360)
	panel.position = Vector2(296, 144)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(panel)

	# Border
	for bd in [
		[Vector2(296,144), Vector2(560,2)],
		[Vector2(296,502), Vector2(560,2)],
		[Vector2(296,144), Vector2(2,360)],
		[Vector2(854,144), Vector2(2,360)],
	]:
		var bl := ColorRect.new()
		bl.position = bd[0]; bl.size = bd[1]
		bl.color = Color(0.55, 0.38, 0.15, 0.9)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ov.add_child(bl)

	# Title
	var title := Label.new()
	title.text = "— Before You Engrave —"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(560, 44)
	title.position = Vector2(296, 160)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.88, 0.72, 0.38))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frak: title.add_theme_font_override("font", frak)
	ov.add_child(title)

	# Question
	var q := Label.new()
	q.text = "Who placed the poison in Lord Pemberton's cup?"
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.size = Vector2(480, 56)
	q.position = Vector2(336, 214)
	q.add_theme_font_size_override("font_size", 14)
	q.add_theme_color_override("font_color", Color(0.82, 0.80, 0.76))
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if elite: q.add_theme_font_override("font", elite)
	ov.add_child(q)

	# Feedback label
	var fb := Label.new()
	fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fb.size = Vector2(480, 28)
	fb.position = Vector2(336, 456)
	fb.add_theme_font_size_override("font_size", 12)
	fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if elite: fb.add_theme_font_override("font", elite)
	ov.add_child(fb)

	# Answer choices
	var choices := [
		["Lord Pemberton himself", false],
		["Harwick, the butler",    false],
		["Clara Voss, the ward",   true],
		["An unknown assailant",   false],
	]

	var btn_y : float = 282.0
	for choice in choices:
		var label_txt : String = choice[0]
		var is_correct : bool  = choice[1]
		var btn := Button.new()
		btn.text = label_txt
		btn.size = Vector2(400, 40)
		btn.position = Vector2(376, btn_y)
		var sbn : StyleBoxFlat = StyleBoxFlat.new()
		sbn.bg_color = Color(0.08,0.06,0.04,0.95); sbn.border_color = Color(0.55,0.42,0.22)
		sbn.set_border_width_all(2); sbn.set_corner_radius_all(3)
		var sbh : StyleBoxFlat = StyleBoxFlat.new()
		sbh.bg_color = Color(0.18,0.13,0.07,0.98); sbh.border_color = Color(0.85,0.68,0.35)
		sbh.set_border_width_all(2); sbh.set_corner_radius_all(3)
		btn.add_theme_stylebox_override("normal",  sbn)
		btn.add_theme_stylebox_override("hover",   sbh)
		btn.add_theme_stylebox_override("pressed", sbn.duplicate())
		btn.add_theme_color_override("font_color",       Color(0.80, 0.76, 0.68))
		btn.add_theme_color_override("font_hover_color", Color(1.00, 0.96, 0.86))
		btn.add_theme_font_size_override("font_size", 13)
		if elite: btn.add_theme_font_override("font", elite)
		btn.pressed.connect(func():
			if is_correct:
				GameState.complete_deduction()
				fb.text = "✦  Correct. Clara Voss. She used Harwick as her instrument."
				fb.add_theme_color_override("font_color", Color(0.35, 0.95, 0.50))
				# Disable all buttons
				for child in ov.get_children():
					if child is Button: child.disabled = true
				await get_tree().create_timer(1.6).timeout
				ov.queue_free()
				# Now let the player engrave freely
			else:
				fb.text = "✗  The evidence points elsewhere. Look again."
				fb.add_theme_color_override("font_color", Color(0.95, 0.35, 0.35))
				GameState.add_restlessness(GameState.REST_PER_WRONG)
				btn.modulate = Color(0.5, 0.5, 0.5)
				btn.disabled = true
		)
		ov.add_child(btn)
		btn_y += 46.0
