extends CanvasLayer

signal selection_done(player_name: String, avatar_idx: int)

var _selected_avatar := 0
var _avatar_btns : Array[Button] = []
var _avatar_cards : Array[Panel] = []
var _started := false

# Display order: Easy → Hard. game_idx = GameState.player_avatar value
const AVATARS := [
	{
		"label": "The Investigator",
		"color": Color(0.6, 0.8, 1.0),
		"ability": "All clues pre-discovered.\nPuzzles already solved.\nWalk straight to every ghost.",
		"sprite": "res://assets/sprites/player/idle_investigator.png",
		"game_idx": 0,
		"difficulty": "Easy",
		"diff_color": Color(0.35, 0.90, 0.45),
	},
	{
		"label": "The Scribe",
		"color": Color(1.0, 0.85, 0.5),
		"ability": "Casebook arrives pre-filled.\nGhosts stay calm longer.\nMistakes cost you less.",
		"sprite": "res://assets/sprites/player/idle_scribe.png",
		"game_idx": 2,
		"difficulty": "Medium",
		"diff_color": Color(0.95, 0.80, 0.25),
	},
	{
		"label": "The Mystic",
		"color": Color(0.8, 0.6, 1.0),
		"ability": "Every ghost's sorrow visible\nfrom your first word.\nRead them before they flee.",
		"sprite": "res://assets/sprites/player/idle_witch.png",
		"game_idx": 1,
		"difficulty": "Hard",
		"diff_color": Color(0.95, 0.50, 0.20),
	},
	{
		"label": "The Wanderer",
		"color": Color(0.5, 0.9, 0.6),
		"ability": "Luck reveals two letters\nin every word puzzle.\nEverything else is on you.",
		"sprite": "res://assets/sprites/player/idle_wanderer.png",
		"game_idx": 3,
		"difficulty": "Very Hard",
		"diff_color": Color(0.90, 0.25, 0.25),
	},
]

func _ready() -> void:
	add_to_group("avatar_select")
	visible = true
	_build_ui()

func _mk_lbl(txt:String,x:float,y:float,w:float,h:float,fs:int,col:Color,centre:bool,fnt:FontFile=null)->Label:
	var l := Label.new()
	l.text=txt; l.position=Vector2(x,y); l.size=Vector2(w,h)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",col)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if centre: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if fnt: l.add_theme_font_override("font",fnt)
	return l

func _build_ui() -> void:
	var frak : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")
	var elite: FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")

	# ── Background ─────────────────────────────────────────────────────────
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.06, 0.98)
	bg.size = Vector2(1152, 648)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Subtle top border line
	var top_line := ColorRect.new()
	top_line.color = Color(0.25, 0.22, 0.32, 0.8)
	top_line.size = Vector2(1152, 1)
	top_line.position = Vector2(0, 0)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_line)

	# ── Title section ──────────────────────────────────────────────────────
	var title := _mk_lbl("Gravestone Editor", 0, 32, 1152, 56, 38, Color(0.95,0.93,0.85), true, frak)
	add_child(title)

	var divider := ColorRect.new()
	divider.color = Color(0.25, 0.22, 0.30, 0.6)
	divider.size = Vector2(320, 1)
	divider.position = Vector2(416, 96)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(divider)

	var sub := _mk_lbl("The dead are waiting.  Choose who you are.", 0, 104, 1152, 22, 13, Color(0.50,0.48,0.55), true, elite)
	add_child(sub)

	# ── Name input section ─────────────────────────────────────────────────
	var name_lbl := _mk_lbl("Your name", 416, 142, 100, 22, 11, Color(0.45,0.43,0.50), false, elite)
	add_child(name_lbl)

	var name_bg := ColorRect.new()
	name_bg.color = Color(0.08, 0.07, 0.10, 0.9)
	name_bg.size = Vector2(320, 36)
	name_bg.position = Vector2(416, 164)
	name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_bg)
	var name_border := ColorRect.new()
	name_border.color = Color(0.22, 0.20, 0.28, 0.8)
	name_border.size = Vector2(320, 1)
	name_border.position = Vector2(416, 199)
	name_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_border)

	var name_input := LineEdit.new()
	name_input.name = "NameInput"
	name_input.placeholder_text = "Enter your name..."
	name_input.position = Vector2(416, 164)
	name_input.size = Vector2(320, 36)
	name_input.add_theme_font_size_override("font_size", 14)
	name_input.add_theme_color_override("font_color", Color(0.90, 0.88, 0.80))
	name_input.add_theme_color_override("font_placeholder_color", Color(0.35, 0.33, 0.40))
	if elite: name_input.add_theme_font_override("font", elite)
	add_child(name_input)

	# ── Avatar select label ────────────────────────────────────────────────
	var av_lbl := _mk_lbl("Choose your path  ·  ordered from easiest to hardest", 0, 218, 1152, 22, 11, Color(0.40,0.38,0.46), true, elite)
	add_child(av_lbl)

	# ── Avatar cards ───────────────────────────────────────────────────────
	var card_w := 210
	var gap    := 18
	var total_w := 4 * card_w + 3 * gap
	var start_x := (1152 - total_w) / 2

	for i in AVATARS.size():
		var av : Dictionary = AVATARS[i]
		var cx : float = start_x + i * (card_w + gap)
		var diff_col : Color = av.get("diff_color", Color(0.5, 0.5, 0.5))

		# Card background
		var card := Panel.new()
		card.position = Vector2(cx, 242)
		card.size = Vector2(card_w, 240)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)
		_avatar_cards.append(card)

		# Card style — dark with subtle border
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.07, 0.06, 0.09)
		style.border_color = Color(0.18, 0.16, 0.24)
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		card.add_theme_stylebox_override("panel", style)

		# Character sprite preview
		var sprite_tex : Texture2D = load(av["sprite"])
		if sprite_tex:
			var spr := TextureRect.new()
			spr.texture = sprite_tex
			spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			spr.size = Vector2(72, 72)
			spr.position = Vector2((card_w - 72)/2, 14)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(spr)

		# Name
		var name_l := _mk_lbl(av["label"], 0, 94, card_w, 24, 13, av["color"], true, elite)
		card.add_child(name_l)

		# Divider under name
		var cdiv := ColorRect.new()
		cdiv.color = Color(av["color"].r, av["color"].g, av["color"].b, 0.2)
		cdiv.size = Vector2(card_w - 32, 1)
		cdiv.position = Vector2(16, 120)
		cdiv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cdiv)

		# Ability text — 3 lines, slightly taller box
		var ab_lbl := _mk_lbl(av["ability"], 12, 126, card_w-24, 54, 10, Color(0.55,0.53,0.48), true, elite)
		card.add_child(ab_lbl)

		# Difficulty badge — coloured bg strip with centred label
		var diff_bg := ColorRect.new()
		diff_bg.color    = Color(diff_col.r, diff_col.g, diff_col.b, 0.18)
		diff_bg.size     = Vector2(card_w, 22)
		diff_bg.position = Vector2(0, 184)
		diff_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(diff_bg)
		var diff_lbl := _mk_lbl(av.get("difficulty", ""), 0, 184, card_w, 22, 11, diff_col, true, elite)
		diff_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.add_child(diff_lbl)

		# Select button
		var sel_btn := Button.new()
		sel_btn.text = "Select"
		sel_btn.position = Vector2(30, 210)
		sel_btn.size = Vector2(card_w - 60, 26)
		sel_btn.add_theme_font_size_override("font_size", 12)
		var idx : int = i
		sel_btn.pressed.connect(func(): _select_avatar(idx))
		card.add_child(sel_btn)
		_avatar_btns.append(sel_btn)

	# ── Enter button ───────────────────────────────────────────────────────
	var enter_bg := ColorRect.new()
	enter_bg.color = Color(0.12, 0.10, 0.16, 0.9)
	enter_bg.size = Vector2(360, 52)
	enter_bg.position = Vector2(396, 488)
	enter_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(enter_bg)

	var start_btn := Button.new()
	start_btn.name = "StartBtn"
	start_btn.text = "⚰   Enter the Graveyard   ⚰"
	start_btn.position = Vector2(396, 488)
	start_btn.size = Vector2(360, 52)
	start_btn.add_theme_font_size_override("font_size", 16)
	if frak: start_btn.add_theme_font_override("font", frak)
	start_btn.pressed.connect(_on_start)
	add_child(start_btn)

	# Bottom hint
	var hint := _mk_lbl("Each path sees the graveyard differently. All paths lead to the same truth.", 0, 552, 1152, 20, 10, Color(0.28,0.26,0.32), true, elite)
	add_child(hint)

	_select_avatar(0)

func _select_avatar(idx: int) -> void:
	_selected_avatar = idx
	for i in _avatar_btns.size():
		_avatar_btns[i].text = "✓ Chosen" if i == idx else "Select"
		_avatar_btns[i].modulate = Color(1.0, 0.9, 0.3) if i == idx else Color(0.8, 0.8, 0.8)
		# Highlight selected card
		if i < _avatar_cards.size():
			var style := StyleBoxFlat.new()
			var av_col : Color = AVATARS[i]["color"]
			style.bg_color = Color(0.10, 0.09, 0.14) if i == idx else Color(0.07, 0.06, 0.09)
			style.border_color = Color(av_col.r*0.7, av_col.g*0.7, av_col.b*0.7, 0.9) if i == idx else Color(0.18, 0.16, 0.24)
			style.set_border_width_all(2 if i == idx else 1)
			style.set_corner_radius_all(4)
			_avatar_cards[i].add_theme_stylebox_override("panel", style)

func _on_start() -> void:
	if _started: return
	_started = true
	var name_input : Node = get_node_or_null("NameInput")
	var player_name : String = ""
	if name_input:
		player_name = (name_input as LineEdit).text.strip_edges()
	if player_name.is_empty():
		player_name = AVATARS[_selected_avatar]["label"]
	# Remap display index → GameState avatar index
	_selected_avatar = AVATARS[_selected_avatar].get("game_idx", _selected_avatar)
	var fade := ColorRect.new()
	fade.color = Color(0,0,0,0)
	fade.size = Vector2(1152, 648)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	var tw : Tween = create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.5)
	await tw.finished
	emit_signal("selection_done", player_name, _selected_avatar)
	queue_free()
