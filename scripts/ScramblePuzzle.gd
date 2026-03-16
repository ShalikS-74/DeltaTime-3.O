extends CanvasLayer

signal solved

var _ghost_id := -1
var _started := false

@onready var panel: Panel = $Panel
@onready var title_lbl: Label = $Panel/VBox/TitleLbl
@onready var hint_lbl: Label = $Panel/VBox/HintLbl
@onready var scramble_row: HBoxContainer = $Panel/VBox/ScrambleRow
@onready var answer_row: HBoxContainer = $Panel/VBox/AnswerRow
@onready var feedback_lbl: Label = $Panel/VBox/FeedbackLbl
@onready var check_btn: Button = $Panel/VBox/BtnRow/CheckBtn
@onready var close_btn: Button = $Panel/VBox/BtnRow/CloseBtn

const GHOST_PUZZLES: Array = [
	{"type":"scramble","word":"BETRAYED","hint":"What the Lord felt in his final moments — by those closest to him."},
	{"type":"scramble","word":"UNWITTING","hint":"The word that separates Harwick's guilt from true innocence."},
	{"type":"scramble","word":"CULPABLE","hint":"The word Clara spent her whole life running from."},
	{"type":"scramble","word":"DESTINY","hint":"What she could read for others but never for herself."},
	{"type":"scramble","word":"BEEHIVE","hint":"Where the Professor's heart truly lived, among the hum."},
	{"type":"scramble","word":"GRUMBLE","hint":"Granny Dot's greatest talent and her secret to longevity."},
	{"type":"scramble","word":"CLICKBAIT","hint":"How Braxton lived his whole life — seen by millions, known by none."},
	{"type":"scramble","word":"SAFFRON","hint":"Chef Fuoco's signature ingredient. Gerald Fitch called it 'adequate'."},
	{"type":"scramble","word":"LOSTMAP","hint":"Derek's most prized possession — and his most fitting memorial."},
]

var _target_word := ""
var _letters: Array[String] = []
var _letter_btns: Array[Button] = []
var _answer_btns: Array[Button] = []

func _ready() -> void:
	add_to_group("scramble_panel")
	visible = false
	check_btn.pressed.connect(_on_check)
	close_btn.pressed.connect(_on_close)
	_style_panel()

func _style_panel() -> void:
	var frak  : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf") as FontFile
	var elite : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf") as FontFile
	# Panel background — dark gothic
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.04, 0.03, 0.06, 0.97)
	ps.border_color = Color(0.45, 0.32, 0.14, 0.85)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", ps)
	# Title font
	if frak and is_instance_valid(title_lbl):
		title_lbl.add_theme_font_override("font", frak)
		title_lbl.add_theme_font_size_override("font_size", 20)
		title_lbl.add_theme_color_override("font_color", Color(0.92, 0.82, 0.55))
	# Hint font
	if elite and is_instance_valid(hint_lbl):
		hint_lbl.add_theme_font_override("font", elite)
		hint_lbl.add_theme_font_size_override("font_size", 11)
		hint_lbl.add_theme_color_override("font_color", Color(0.60, 0.58, 0.52))
	# Feedback font
	if elite and is_instance_valid(feedback_lbl):
		feedback_lbl.add_theme_font_override("font", elite)
	# Button shared style
	var sn : StyleBoxFlat = StyleBoxFlat.new()
	sn.bg_color = Color(0.07,0.05,0.10,0.95); sn.border_color = Color(0.55,0.40,0.18)
	sn.set_border_width_all(2); sn.set_corner_radius_all(3)
	var sh : StyleBoxFlat = StyleBoxFlat.new()
	sh.bg_color = Color(0.16,0.12,0.22,0.98); sh.border_color = Color(0.85,0.68,0.32)
	sh.set_border_width_all(2); sh.set_corner_radius_all(3)
	for btn in [check_btn, close_btn]:
		if not is_instance_valid(btn): continue
		btn.add_theme_stylebox_override("normal",  sn.duplicate())
		btn.add_theme_stylebox_override("hover",   sh.duplicate())
		btn.add_theme_stylebox_override("pressed", sn.duplicate())
		btn.add_theme_color_override("font_color",       Color(0.88, 0.82, 0.68))
		btn.add_theme_color_override("font_hover_color", Color(1.00, 0.96, 0.80))
		btn.add_theme_font_size_override("font_size", 13)
		if elite: btn.add_theme_font_override("font", elite)

func show_puzzle(ghost_id: int) -> void:
	if ghost_id < 0 or ghost_id >= GHOST_PUZZLES.size(): return
	if ghost_id >= GameState.ghosts.size(): return
	_ghost_id = ghost_id
	_started = false
	var g: Dictionary = GameState.ghosts[ghost_id]
	var puzzle: Dictionary = GHOST_PUZZLES[ghost_id]
	_target_word = puzzle["word"].to_upper()
	# BUG FIX: operator precedence — wrap ternary properly
	title_lbl.text = (g["name"] + "  " + g["emoji"]) if g.has("emoji") else g["name"]
	hint_lbl.text = "🔍  " + puzzle["hint"] + "\n\nUnscramble the word to unlock the epitaph."
	_letters.assign(_target_word.split(""))
	_letters.shuffle()
	feedback_lbl.text = ""
	check_btn.disabled = false
	_build_letter_buttons()
	_build_answer_slots()
	# The Wanderer: pre-fill two correct letters at random positions
	if GameState.player_avatar == 3:
		_prefill_two_letters()
	visible = true

func _build_letter_buttons() -> void:
	for c in scramble_row.get_children(): c.queue_free()
	_letter_btns.clear()
	for i in _letters.size():
		var letter: String = _letters[i]
		var btn := Button.new()
		btn.text = letter
		btn.custom_minimum_size = Vector2(44, 44)
		btn.add_theme_font_size_override("font_size", 18)
		var elite2 : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf") as FontFile
		if elite2: btn.add_theme_font_override("font", elite2)
		var ls := StyleBoxFlat.new()
		ls.bg_color = Color(0.10, 0.08, 0.16, 0.95)
		ls.border_color = Color(0.50, 0.38, 0.18, 0.90)
		ls.set_border_width_all(2); ls.set_corner_radius_all(3)
		var lh := StyleBoxFlat.new()
		lh.bg_color = Color(0.22, 0.16, 0.32, 0.98)
		lh.border_color = Color(0.85, 0.68, 0.30, 1.0)
		lh.set_border_width_all(2); lh.set_corner_radius_all(3)
		btn.add_theme_stylebox_override("normal",  ls)
		btn.add_theme_stylebox_override("hover",   lh)
		btn.add_theme_stylebox_override("pressed", ls)
		btn.add_theme_color_override("font_color",       Color(0.95, 0.90, 0.70))
		btn.add_theme_color_override("font_hover_color", Color(1.00, 0.98, 0.85))
		var idx: int = i
		btn.pressed.connect(func(): _pick_letter(idx))
		scramble_row.add_child(btn)
		_letter_btns.append(btn)

func _build_answer_slots() -> void:
	for c in answer_row.get_children(): c.queue_free()
	_answer_btns.clear()
	for i in _target_word.length():
		var btn := Button.new()
		btn.text = "_"
		btn.custom_minimum_size = Vector2(44, 44)
		btn.add_theme_font_size_override("font_size", 18)
		var elite3 : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf") as FontFile
		if elite3: btn.add_theme_font_override("font", elite3)
		var slot_sn := StyleBoxFlat.new()
		slot_sn.bg_color = Color(0.06, 0.05, 0.10, 0.90)
		slot_sn.border_color = Color(0.30, 0.28, 0.38, 0.70)
		slot_sn.set_border_width_all(1); slot_sn.set_corner_radius_all(3)
		var ah := StyleBoxFlat.new()
		ah.bg_color = Color(0.14, 0.10, 0.20, 0.95)
		ah.border_color = Color(0.65, 0.50, 0.22, 0.90)
		ah.set_border_width_all(2); ah.set_corner_radius_all(3)
		btn.add_theme_stylebox_override("normal",  slot_sn)
		btn.add_theme_stylebox_override("hover",   ah)
		btn.add_theme_stylebox_override("pressed", slot_sn)
		btn.add_theme_color_override("font_color",       Color(0.70, 0.68, 0.80))
		btn.add_theme_color_override("font_hover_color", Color(0.95, 0.90, 0.70))
		var idx: int = i
		btn.pressed.connect(func(): _unpick_letter(idx))
		answer_row.add_child(btn)
		_answer_btns.append(btn)

func _pick_letter(idx: int) -> void:
	if idx < 0 or idx >= _letter_btns.size(): return
	var btn: Button = _letter_btns[idx]
	if not is_instance_valid(btn) or not btn.visible: return
	for i in _answer_btns.size():
		if _answer_btns[i].text == "_":
			_answer_btns[i].text = btn.text
			_answer_btns[i].set_meta("source_idx", idx)
			btn.visible = false
			feedback_lbl.text = ""
			AudioManager.play_select()
			break

func _unpick_letter(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= _answer_btns.size(): return
	var btn: Button = _answer_btns[slot_idx]
	if not is_instance_valid(btn) or btn.text == "_": return
	var src_idx: int = btn.get_meta("source_idx", -1)
	if src_idx >= 0 and src_idx < _letter_btns.size():
		if is_instance_valid(_letter_btns[src_idx]):
			_letter_btns[src_idx].visible = true
	btn.text = "_"

func _prefill_two_letters() -> void:
	# Fill 2 correct letters at random non-overlapping positions (Wanderer gift)
	if _target_word.length() < 2 or _answer_btns.is_empty(): return
	var slots : Array = range(_target_word.length())
	slots.shuffle()
	var filled : int = 0
	for slot_idx in slots:
		if filled >= 2: break
		var correct_letter : String = _target_word[slot_idx]
		for i in _letter_btns.size():
			if is_instance_valid(_letter_btns[i]) and _letter_btns[i].text == correct_letter and _letter_btns[i].visible:
				_answer_btns[slot_idx].text = correct_letter
				_answer_btns[slot_idx].set_meta("source_idx", i)
				_letter_btns[i].visible = false
				_answer_btns[slot_idx].modulate = Color(0.5, 0.9, 0.6)
				filled += 1
				break

func _on_check() -> void:
	if _started: return
	var assembled: String = ""
	for btn in _answer_btns:
		assembled += btn.text
	# Don't allow checking with unfilled slots
	if "_" in assembled:
		feedback_lbl.text = "✗  Fill all the slots first."
		feedback_lbl.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3))
		return
	if assembled == _target_word:
		_started = true
		feedback_lbl.text = "✦  Correct! The epitaph is now unlocked."
		feedback_lbl.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5))
		AudioManager.play_solve()
		check_btn.disabled = true
		close_btn.disabled = true
		await get_tree().create_timer(1.0).timeout
		visible = false
		# Mark puzzle solved so ghost panel can open
		if _ghost_id >= 0:
			GameState.find_clue(_ghost_id)
			GameState.mark_puzzle_solved(_ghost_id)
			GameState.open_ghost(_ghost_id)
		get_tree().call_group("player", "unlock")
		emit_signal("solved")
	else:
		feedback_lbl.text = "✗  Not quite. Try again."
		feedback_lbl.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
		AudioManager.play_wrong()

func _on_close() -> void:
	# Close the puzzle without solving — player can return to try again
	visible = false
	_ghost_id = -1
	get_tree().call_group("player", "unlock")


