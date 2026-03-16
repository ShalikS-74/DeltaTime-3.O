extends Node2D

const VW := 1152.0
const VH := 648.0
const GROUND_Y := 500.0
const WORLD_W  := 3200.0

const ALL_GRAVE_X : Array = [
	300.0, 600.0, 900.0,        # Chapter 1 — 3 graves
	1350.0, 1650.0, 1950.0,     # Chapter 2 — 3 graves
	2400.0, 2700.0, 3000.0      # Chapter 3 — 3 graves
]
const GRAVE_Y  : float = 500.0   # = GROUND_Y so tombstone base sits on ground
const CLUE_Y   : float = 462.0   # player chin height — just above ground level

var _camera_x     := 0.0
var _stars        : Array = []
var _raindrops    : Array = []
var _fog_rects    : Array = []
var _flash        : ColorRect = null
var _flash_t      := 0.0
var _hint_lbl     : Label = null
var _hint_t       := 0.0
var _progress_lbl     : Label = null
var _progress_bar     : ColorRect = null
var _progress_fill    : ColorRect = null   # kept for compat, unused in new system
var _progress_segs    : Array = []         # 9 segment ColorRects
var _progress_missed  : int = 0
var _rest_bar         : ColorRect = null   # restlessness bar background
var _rest_fill        : ColorRect = null   # restlessness bar fill
var _rest_lbl         : Label = null       # skull + label
var _crack_overlay    : ColorRect = null   # red vignette at high restlessness
var _player       : Node2D = null
var _grave_areas  : Array = []
var _clue_items       : Array = []
var _letter_pieces    : Array = []   # split letter scrolls for murder mystery
var _chapter_signs: Array = []
var _candles      : Array = []
var _flicker_t    : float = 0.0
var _sway_nodes   : Array = []
var _parallax_bg  : Array = []
var _wisps        : Array = []   # ambient ghost wisps drifting in background

# ── TIMER ──────────────────────────────────────────────────────────────────
const TOTAL_TIME  : float = 300.0   # 5 minutes — tense but fair
var _time_left    : float = TOTAL_TIME
var _timer_lbl    : Label = null
var _timer_bar    : ColorRect = null   # kept for compat, unused
var _timer_fill   : ColorRect = null   # kept for compat, unused
var _moon_lbl     : Label = null       # moon phase emoji
var _moon_time_lbl: Label = null       # MM:SS text under moon
var _sky_nodes    : Array = []   # day sky sprites, fades in at dawn
var _cloud_nodes  : Array = []   # animated clouds for dawn
var _game_over    : bool  = false
var _casebook_open   : bool = false
var _casebook_overlay : CanvasLayer = null
var _casebook_btn    : Button = null



func _ready() -> void:
	add_to_group("graveyard")
	randomize()
	_build_base()
	_build_all_graves()
	# Init per-ghost patience timers — patience 0.0=very impatient, 1.0=extremely patient
	# ditch_time = TOTAL_TIME * (0.4 + patience * 0.55)  → range 40%–95% of game time
	for i in GameState.ghosts.size():
		var p : float = float(GameState.ghosts[i].get("patience", 0.5))
		_ghost_ditch_t.append(TOTAL_TIME * (0.40 + p * 0.55))
		_ghost_ditched.append(false)
	GameState.ghost_solved.connect(_on_ghost_solved)
	GameState.ghost_opened.connect(_on_ghost_opened)
	GameState.chapter_changed.connect(_on_chapter_changed)
	GameState.all_solved.connect(_on_all_solved)
	GameState.restlessness_maxed.connect(_on_restlessness_maxed)
	GameState.all_resolved.connect(_on_all_resolved_early)
	GameState.ghost_wrong.connect(_on_ghost_wrong)
	await get_tree().process_frame
	if _player: _player.lock()
	if GameState.skip_select:
		GameState.skip_select = false
		_apply_avatar_sprites(GameState.player_avatar)
		var nl : Node = get_node_or_null("PlayerNameLbl")
		if nl: (nl as Label).text = GameState.player_name
		_gate_entrance()
	else:
		var av_scene: PackedScene = load("res://scenes/avatar_select.tscn") as PackedScene
		if av_scene:
			var av_node = av_scene.instantiate()
			add_child(av_node)
			av_node.connect("selection_done", _on_avatar_selected)
		else:
			_gate_entrance()

func _on_chapter_changed(chapter: int) -> void:
	if _player: _player.lock()
	# Show ghosts for newly unlocked chapter
	for area in _grave_areas:
		if not is_instance_valid(area): continue
		var gid : int = area.get("ghost_id")
		var chapter_of_ghost : int = gid / 3
		for child in area.get_children():
			if child.get_script() and child.get_script().get_path().contains("ghost_float"):
				child.visible = (chapter_of_ghost <= chapter)
	get_tree().call_group("chapter_card", "show_card", chapter)

func _on_avatar_selected(pname: String, avatar_idx: int) -> void:
	GameState.player_name = pname
	GameState.player_avatar = avatar_idx
	# Swap character sprites based on avatar
	_apply_avatar_sprites(avatar_idx)
	var name_lbl: Node = get_node_or_null("PlayerNameLbl")
	if name_lbl:
		(name_lbl as Label).text = pname
	_gate_entrance()

func _apply_avatar_sprites(avatar_idx: int) -> void:
	if not _player: return
	var sprite: Sprite2D = null
	for child in _player.get_children():
		if child is Sprite2D:
			sprite = child as Sprite2D
			break
	if not sprite: return
	var idle_path: String
	var w1_path: String
	var w2_path: String
	match avatar_idx:
		0: # Investigator
			idle_path = "res://assets/sprites/player/idle_investigator.png"
			w1_path   = "res://assets/sprites/player/walk1_investigator.png"
			w2_path   = "res://assets/sprites/player/walk2_investigator.png"
		1: # Witch
			idle_path = "res://assets/sprites/player/idle_witch.png"
			w1_path   = "res://assets/sprites/player/walk1_witch.png"
			w2_path   = "res://assets/sprites/player/walk2_witch.png"
		2: # Scribe
			idle_path = "res://assets/sprites/player/idle_scribe.png"
			w1_path   = "res://assets/sprites/player/walk1_scribe.png"
			w2_path   = "res://assets/sprites/player/walk2_scribe.png"
		3: # Wanderer
			idle_path = "res://assets/sprites/player/idle_wanderer.png"
			w1_path   = "res://assets/sprites/player/walk1_wanderer.png"
			w2_path   = "res://assets/sprites/player/walk2_wanderer.png"
		_:
			idle_path = "res://assets/sprites/player/idle_investigator.png"
			w1_path   = "res://assets/sprites/player/walk1_investigator.png"
			w2_path   = "res://assets/sprites/player/walk2_investigator.png"
	var idle_tex: Texture2D = load(idle_path)
	var w1_tex:   Texture2D = load(w1_path)
	var w2_tex:   Texture2D = load(w2_path)
	if idle_tex:
		sprite.texture = idle_tex
		_player.set("_idle_tex", idle_tex)
	var walk_arr: Array[Texture2D] = []
	if w1_tex: walk_arr.append(w1_tex)
	if w2_tex: walk_arr.append(w2_tex)
	if walk_arr.size() > 0:
		_player.set("_walk_tex", walk_arr)

func _gate_entrance() -> void:
	if not _player: return
	_player.lock()
	_player.position.x = 60
	var tw: Tween = create_tween()
	tw.tween_property(_player, "position:x", 200.0, 1.2).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_player.unlock()
	apply_avatar_abilities()

func _build_base() -> void:
	var frak : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")
	var elite : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")

	# ── SKY: single deep night ColorRect — replaced bg0 tiling to fix overlap ─
	var _night_bg := ColorRect.new()
	_night_bg.color = Color(0.04, 0.04, 0.12)
	_night_bg.size  = Vector2(WORLD_W, VH)
	_night_bg.position = Vector2.ZERO
	_night_bg.z_index = -10
	_night_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_night_bg)

	# Layer 2: day sky.png — initially invisible, fades in at dawn
	var sky_day_tex : Texture2D = load("res://level/background/sky.png")
	if sky_day_tex:
		var sdw := float(sky_day_tex.get_width())
		var sdh := float(sky_day_tex.get_height())
		var dtx := 0.0
		while dtx < WORLD_W:
			var ds := Sprite2D.new()
			ds.texture = sky_day_tex
			ds.centered = false
			ds.scale = Vector2(VW / sdw, VH / sdh)
			ds.position = Vector2(dtx, 0)
			ds.modulate.a = 0.0   # invisible until dawn
			add_child(ds)
			_parallax_bg.append({"node": ds, "base_x": dtx, "factor": 0.08})
			_sky_nodes.append(ds)   # reuse array, dawn logic handles alpha
			dtx += VW

	# Clouds: scattered, slow drift — start invisible, appear at dawn
	var cloud_tex : Texture2D = load("res://level/background/cloud_1.webp")
	if cloud_tex:
		for ci in 8:
			var cspr := Sprite2D.new()
			cspr.texture = cloud_tex
			cspr.centered = false
			var csc := randf_range(2.0, 3.5)
			cspr.scale = Vector2(csc, csc)
			cspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			cspr.position = Vector2(
				randf_range(0, WORLD_W),
				randf_range(20, 180)
			)
			cspr.modulate.a = 0.0   # invisible at night
			add_child(cspr)
			_cloud_nodes.append({"node": cspr, "spd": randf_range(8.0, 18.0)})

	# Moon
	var moon_tex : Texture2D = load("res://assets/sprites/background/moon.png")
	if moon_tex:
		var ms := Sprite2D.new()
		ms.texture = moon_tex
		ms.centered = true
		ms.position = Vector2(WORLD_W * 0.3, 90)
		ms.scale = Vector2(2.5, 2.5)
		ms.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(ms)
		_parallax_bg.append({"node": ms, "base_x": WORLD_W * 0.3, "factor": 0.15})

	# Stars
	var star_count : int = 0 if GameState.weather == "storm" else 80
	for _si in star_count:
		var s := ColorRect.new()
		var sz := randf_range(1.2, 2.8)
		s.size = Vector2(sz, sz)
		s.position = Vector2(randf_range(0, WORLD_W), randf_range(10, GROUND_Y - 120))
		s.color = Color(0.9, 0.9, 0.95, randf_range(0.4, 1.0))
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(s)
		_stars.append({"n": s, "a": s.color.a, "t": randf_range(0, TAU)})

	# BG layer 2
	var bg1_tex : Texture2D = load("res://assets/sprites/background/bg1.png")
	if bg1_tex:
		var b1w := float(bg1_tex.get_width())
		var b1h := float(bg1_tex.get_height())
		var b1x := 0.0
		while b1x < WORLD_W:
			var bg1 := Sprite2D.new()
			bg1.texture = bg1_tex
			bg1.centered = false
			bg1.scale = Vector2(VW / b1w, VH / b1h)
			bg1.position = Vector2(b1x, 0)
			bg1.modulate = Color(1, 1, 1, 0.45)
			add_child(bg1)
			_parallax_bg.append({"node": bg1, "base_x": b1x, "factor": 0.20})
			b1x += VW

	# ── GROUND: one_way_platform tiled strip — ALWAYS ON TOP (z=25) ─────────
	var plat_tex : Texture2D = load("res://assets/sprites/platforms/one_way_platform.png")
	var STRIP_H := 22.0
	_cr(Vector2(0, GROUND_Y + STRIP_H), Vector2(WORLD_W, VH), Color(0.032, 0.058, 0.028))
	if plat_tex:
		var src_w := float(plat_tex.get_width())
		var src_h := float(plat_tex.get_height())
		var sc_y := STRIP_H / src_h
		var sc_w := src_w * sc_y
		var n_tiles := int(ceil(WORLD_W / sc_w)) + 2
		for ti in n_tiles:
			var spr := Sprite2D.new()
			spr.texture = plat_tex
			spr.centered = false
			spr.scale = Vector2(sc_y, sc_y)
			spr.position = Vector2(ti * sc_w, GROUND_Y)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.z_index = 25   # HIGHEST — floor grass always on top
			add_child(spr)
		for ti in n_tiles:
			var spr2 := Sprite2D.new()
			spr2.texture = plat_tex
			spr2.centered = false
			spr2.scale = Vector2(sc_y, sc_y)
			spr2.position = Vector2(ti * sc_w - sc_w * 0.5, GROUND_Y)
			spr2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr2.modulate.a = 0.7
			spr2.z_index = 25
			add_child(spr2)
	else:
		_cr(Vector2(0, GROUND_Y), Vector2(WORLD_W, STRIP_H), Color(0.20, 0.45, 0.12))

	# ── STONE GROUND TEXTURE: tiled below the graves (z=1, behind tombstones) ──
	var stone_tex : Texture2D = load("res://assets/sprites/background/ground_stone.jpeg") as Texture2D
	if stone_tex:
		var STONE_H    : float = 120.0
		var stone_src_w : float = float(stone_tex.get_width())
		var stone_src_h : float = float(stone_tex.get_height())
		var stone_sc   : float = STONE_H / stone_src_h
		var stone_tile_w : float = stone_src_w * stone_sc
		var n_stone : int = int(ceil(WORLD_W / stone_tile_w)) + 2
		for ti in n_stone:
			var st := Sprite2D.new()
			st.texture = stone_tex
			st.centered = false
			st.scale = Vector2(stone_sc, stone_sc)
			st.position = Vector2(ti * stone_tile_w, GROUND_Y + STRIP_H)
			st.modulate = Color(0.55, 0.45, 0.38, 0.88)
			st.z_index = 1
			add_child(st)

	# ── FIXED DECOR: 3 trees, 2 rocks, 4 grass spread across WORLD_W ─────
	var bush_tex  : Texture2D = load("res://assets/sprites/decor/grass_new.webp")
	var tree1_tex : Texture2D = load("res://assets/sprites/decor/tree_1.webp")
	var rock1_tex : Texture2D = load("res://assets/sprites/decor/rock_1_new.webp")

	# Spread 9 decor slots evenly across the world
	var decor_layout := [
		[100.0,  1, 2.0],   # tree — well before first grave (300)
		[750.0,  0, 1.8],   # grass — between grave 600 and 900
		[1120.0, 2, 1.5],   # rock — between grave 900 and 1350
		[1500.0, 1, 1.9],   # tree — midway 1350–1650
		[1800.0, 0, 1.7],   # grass — midway 1650–1950
		[2160.0, 2, 1.6],   # rock — between grave 1950 and 2400
		[2540.0, 0, 1.8],   # grass — between grave 2400 and 2700
		[2855.0, 1, 1.9],   # tree — between grave 2700 and 3000
		[3120.0, 0, 1.6],   # grass — after last grave
	]
	for d in decor_layout:
		var bx    : float = d[0]
		var dtype : int   = d[1]
		var dsc   : float = d[2]
		var chosen_tex : Texture2D
		var is_tree : bool = false
		match dtype:
			1: chosen_tex = tree1_tex; is_tree = true
			2: chosen_tex = rock1_tex
			_: chosen_tex = bush_tex
		if not chosen_tex: continue
		var bspr := Sprite2D.new()
		bspr.texture = chosen_tex
		bspr.centered = false
		bspr.scale = Vector2(dsc, dsc)
		var sink : float = 8.0 if is_tree else 0.0
		bspr.position = Vector2(
			bx - (chosen_tex.get_width() * dsc) / 2.0,
			GROUND_Y - chosen_tex.get_height() * dsc + sink
		)
		bspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(bspr)
		if is_tree or dtype == 0:
			_sway_nodes.append({
				"node":    bspr,
				"base_sx": dsc,
				"speed":   randf_range(0.7, 1.4),
				"amp":     randf_range(0.012, 0.020),
				"t":       randf_range(0.0, TAU)
			})

	# Section signs between nights
	var frak2 : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")
	var night_labels : Array[String] = ["Night the First", "Night the Second", "Night the Third"]
	var sign_x : Array[float] = [280.0, 1180.0, 2080.0]
	for ni in 3:
		var sign_lbl := Label.new()
		sign_lbl.text = "— " + night_labels[ni] + " —"
		sign_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sign_lbl.size = Vector2(600, 30)
		sign_lbl.position = Vector2(sign_x[ni] - 150, GROUND_Y + 10)
		sign_lbl.add_theme_font_size_override("font_size", 13)
		sign_lbl.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45, 0.7))
		if frak2: sign_lbl.add_theme_font_override("font", frak2)
		sign_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sign_lbl)
		_chapter_signs.append(sign_lbl)



	# Candles near each grave
	var candle_tex : Texture2D = load("res://assets/sprites/decor/candle.png")
	if candle_tex:
		for gx2 in ALL_GRAVE_X:
			for offset in [-55.0, 55.0]:
				var can := Sprite2D.new()
				can.texture = candle_tex
				can.centered = false
				can.scale = Vector2(2.0, 2.0)
				can.position = Vector2(gx2 + offset, GROUND_Y - candle_tex.get_height() * 2.2)
				can.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(can)
				_candles.append(can)

	# ── WEATHER ────────────────────────────────────────────────────────────
	# Always storm for atmosphere
	GameState.weather = "storm"
	_init_rain()
	_init_fog()
	_init_wisps()
	# Start ambient rain sound (looped)
	AudioManager.start_rain()

	# ── LIGHTNING FLASH (z=20, covers everything inc player) ──────────────
	_flash = ColorRect.new()
	_flash.size = Vector2(WORLD_W, VH)
	_flash.color = Color(0.85, 0.88, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.z_index = 20
	add_child(_flash)
	_flash_t = randf_range(1.0, 3.5)

	# ── PLAYER (z=10) ──────────────────────────────────────────────────────
	_player = Node2D.new()
	_player.set_script(load("res://scripts/Player.gd"))
	_player.position = Vector2(60, GROUND_Y - 30)  # 24px * 2.5 / 2 = 30
	_player.z_index = 10
	add_child(_player)
	# Player sprites are 24x24 — scale 2.5 = 60px tall
	await get_tree().process_frame
	if _player:
		for ch in _player.get_children():
			if ch is Sprite2D:
				(ch as Sprite2D).scale = Vector2(2.5, 2.5)
				break

	# ── GRASS OVERLAY (z=15, covers tombstone bases + player feet) ─────────
	_build_grass_overlay()

	# ── UI ─────────────────────────────────────────────────────────────────
	# (title removed from HUD — shown on avatar select screen instead)

	_progress_lbl = _lbl("0 / 9 souls at rest", 14, 10, 300, 28, 15, Color(1.0, 1.0, 1.0), false)
	if frak: _progress_lbl.add_theme_font_override("font", frak)

	# ── Segmented progress bar: 9 slots, green from left (solved), red from right (missed) ──
	_progress_bar = _cr(Vector2(14, 34), Vector2(264, 12), Color(0.06, 0.06, 0.08, 0.92))
	var seg_w : float = 26.0   # each segment width (9 × 26 + 8 gaps of 2 = 250 used)
	var seg_gap : float = 2.0
	for si in 9:
		var seg := ColorRect.new()
		seg.size     = Vector2(seg_w, 12)
		seg.position = Vector2(14 + si * (seg_w + seg_gap), 34)
		seg.color    = Color(0.18, 0.18, 0.22, 0.85)   # neutral grey
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(seg)
		_progress_segs.append(seg)

	# ── TIMER UI: moon phase + time ────────────────────────────────────────
	# Moon phase emoji — large, centered top of screen
	_moon_lbl = Label.new()
	_moon_lbl.text = "🌕"
	_moon_lbl.size = Vector2(120, 48)
	_moon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_moon_lbl.add_theme_font_size_override("font_size", 32)
	_moon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moon_lbl.z_index = 22
	add_child(_moon_lbl)
	# Time text beneath moon
	_moon_time_lbl = Label.new()
	_moon_time_lbl.text = "05:00"
	_moon_time_lbl.size = Vector2(120, 20)
	_moon_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_moon_time_lbl.add_theme_font_size_override("font_size", 13)
	_moon_time_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.90))
	if elite: _moon_time_lbl.add_theme_font_override("font", elite)
	_moon_time_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moon_time_lbl.z_index = 22
	add_child(_moon_time_lbl)
	# Keep _timer_lbl pointing at _moon_time_lbl for compat
	_timer_lbl = _moon_time_lbl

	# ── RESTLESSNESS BAR: skull icon + red fill, bottom-left ─────────────────
	_rest_lbl  = _lbl("💀 restlessness", 14, 72, 180, 16, 10, Color(0.55, 0.22, 0.22), false)
	if elite: _rest_lbl.add_theme_font_override("font", elite)
	_rest_bar  = _cr(Vector2(14, 84), Vector2(160, 6), Color(0.10, 0.06, 0.06, 0.90))
	_rest_fill = _cr(Vector2(14, 84), Vector2(0,   6), Color(0.80, 0.15, 0.15))
	GameState.restlessness_changed.connect(_on_restlessness_changed)

	# (weather label removed from HUD)

	var name_lbl2 := Label.new()
	name_lbl2.name = "PlayerNameLbl"
	name_lbl2.text = GameState.player_name
	name_lbl2.size = Vector2(300, 22)
	name_lbl2.add_theme_font_size_override("font_size", 13)
	name_lbl2.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.90))
	if elite: name_lbl2.add_theme_font_override("font", elite)
	name_lbl2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_lbl2)

	# Vignette
	var vig_top := ColorRect.new()
	vig_top.color = Color(0.0, 0.0, 0.0, 0.55)
	vig_top.size = Vector2(WORLD_W, 70)
	vig_top.position = Vector2(0, 0)
	vig_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig_top)
	var vig_bot := ColorRect.new()
	vig_bot.color = Color(0.0, 0.0, 0.0, 0.45)
	vig_bot.size = Vector2(WORLD_W, 55)
	vig_bot.position = Vector2(0, VH - 55)
	vig_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig_bot)
	# Red crack vignette — only visible at high restlessness
	_crack_overlay = ColorRect.new()
	_crack_overlay.color = Color(0.55, 0.02, 0.02, 0.0)
	_crack_overlay.size = Vector2(WORLD_W, VH)
	_crack_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crack_overlay.z_index = 21
	add_child(_crack_overlay)

	# ── CASEBOOK BUTTON (always visible, top-right HUD) ─────────────────
	_casebook_btn = Button.new()
	_casebook_btn.text = "📖  Casebook"
	_casebook_btn.size = Vector2(130, 30)
	_casebook_btn.add_theme_font_size_override("font_size", 12)
	if elite: _casebook_btn.add_theme_font_override("font", elite)
	_casebook_btn.pressed.connect(_toggle_casebook)
	add_child(_casebook_btn)

	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 14)
	_hint_lbl.add_theme_color_override("font_color", Color(0.90, 0.88, 0.52))
	if elite: _hint_lbl.add_theme_font_override("font", elite)
	_hint_lbl.size = Vector2(852, 28)
	_hint_lbl.modulate.a = 0.0
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_lbl)

func _build_grass_overlay() -> void:
	var gf_tex : Texture2D = load("res://assets/sprites/decor/ground_flowers_new.webp")
	var fl_tex : Texture2D = load("res://assets/sprites/decor/flower_new.webp")
	if not gf_tex and not fl_tex: return
	var sc := 1.1
	# Place sparse grass clusters: 1 flower lamp near each grave + scattered between
	var positions : Array[float] = []
	# Near each grave
	for gx in ALL_GRAVE_X:
		positions.append(gx - 45.0)
		positions.append(gx + 35.0)
	# A few between graves
	for i in range(0, int(WORLD_W), 420):
		positions.append(float(i) + randf_range(60, 160))
	for bx in positions:
		var tex : Texture2D = gf_tex if (randi() % 3 != 0 or not fl_tex) else fl_tex
		if not tex: continue
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = false
		spr.scale = Vector2(sc, sc)
		spr.position = Vector2(bx - (tex.get_width() * sc) / 2.0,
			GROUND_Y - tex.get_height() * sc + 4.0)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.z_index = 15
		add_child(spr)

func _build_all_graves() -> void:
	# ── Skull & bone sprites under each grave ────────────────────────────────
	var skull_tex : Texture2D = load("res://assets/sprites/decor/skull_bone.jpeg") as Texture2D

	for id in GameState.ghosts.size():
		var gx : float = ALL_GRAVE_X[id]
		var area : Area2D = _make_grave(id, gx, GRAVE_Y)
		add_child(area)
		_grave_areas.append(area)
		var clue_node := _make_clue_item(id, gx - 110.0 + randf_range(-20, 20))
		add_child(clue_node)
		_clue_items.append(clue_node)

		# Skull+bone — inside stone ground strip, white JPEG bg removed via shader
		if skull_tex:
			var skull_spr := Sprite2D.new()
			skull_spr.texture = skull_tex
			skull_spr.centered = true
			# 36px wide — compact, fits neatly in ground strip
			var target_w : float = 36.0
			var sc : float = target_w / float(skull_tex.get_width())
			skull_spr.scale = Vector2(sc, sc)
			# Fully below platform strip
			skull_spr.position = Vector2(gx, GROUND_Y + 22.0 + 50.0)
			skull_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			skull_spr.z_index = 19
			# Shader: remove white/light background, keep pixel art sprite
			var sm := ShaderMaterial.new()
			var sh := Shader.new()
			sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tfloat brightness = dot(c.rgb, vec3(0.299, 0.587, 0.114));\n\tfloat alpha = 1.0 - smoothstep(0.72, 0.88, brightness);\n\tCOLOR = vec4(c.rgb * alpha, c.a * alpha);\n}"
			sm.shader = sh
			skull_spr.material = sm
			add_child(skull_spr)
	# ── Split letter pieces for the Pemberton murder mystery ─────────────────
	# Piece 0: near Pemberton grave (grave 0, x=300) — slightly right of his clue scroll
	var piece0 := _make_letter_piece(0, ALL_GRAVE_X[0] + 80.0)
	add_child(piece0)
	_letter_pieces.append(piece0)
	# Piece 1: near Clara grave (grave 2, x=900) — left of her clue scroll
	var piece1 := _make_letter_piece(1, ALL_GRAVE_X[2] + 90.0)
	add_child(piece1)
	_letter_pieces.append(piece1)

func _make_grave(id: int, gx: float, gy: float) -> Area2D:
	var g : Dictionary = GameState.ghosts[id]
	var area := Area2D.new()
	area.set_script(load("res://scripts/grave_click.gd"))
	area.set("ghost_id", id)
	area.position = Vector2(gx, gy)
	area.z_index = 2

	# Tombstone — common for most ghosts, rare (cross-only) for high-rank (ids 0,3,6)
	# area.position.y = GRAVE_Y = GROUND_Y = 500, so bottom of sprite = ground
	var is_high_rank : bool = (id % 3 == 0)  # first of each chapter = high rank
	var tomb_tex : Texture2D
	var sc : float
	var total_rows : float

	if is_high_rank:
		tomb_tex = load("res://assets/sprites/graves/Tombstone_1.png")
		sc = 1.8
		total_rows = 64.0
	else:
		tomb_tex = load("res://assets/sprites/graves/tombstone_common.png")
		sc = 2.2
		total_rows = 32.0

	if tomb_tex:
		var tw : float = float(tomb_tex.get_width())
		var spr := Sprite2D.new()
		spr.texture = tomb_tex
		spr.centered = false
		spr.scale = Vector2(sc, sc)
		if is_high_rank:
			# Cross occupies rows 0-32, base rows 33-63 transparent
			# Anchor row 33 to ground: position.y = -(33 * sc) = -59.4
			spr.position = Vector2(-(tw * sc) / 2.0, -(33.0 * sc))
		else:
			# Common tombstone: full 32 rows visible, anchor row 32 to ground
			spr.position = Vector2(-(tw * sc) / 2.0, -(total_rows * sc))
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		area.add_child(spr)
	else:
		_cr_area(area, g["grave_color"])

	# Collision — around visible stone area
	var col := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	var stone_h : float = total_rows * sc * (0.55 if is_high_rank else 1.0)
	box.size = Vector2(tomb_tex.get_width() * sc * 0.7 if tomb_tex else 60.0, stone_h)
	col.shape = box
	col.position = Vector2(0, -(total_rows * sc) + stone_h / 2.0)
	area.add_child(col)

	# Ghost — just above visible tombstone top
	var ghost_row_h : float = 33.0 if is_high_rank else total_rows
	var ghost_root := Node2D.new()
	ghost_root.set_script(load("res://scripts/ghost_float.gd"))
	ghost_root.set("ghost_id", id)
	ghost_root.position = Vector2(0, -(ghost_row_h * sc) - 14)
	area.add_child(ghost_root)

	var ghost_col : Color = g["color"]
	var f1 : Texture2D = load("res://assets/sprites/ghosts/ghost_idle_f1.png")
	var f2 : Texture2D = load("res://assets/sprites/ghosts/ghost_idle_f2.png")
	if f1 and f2:
		var frames := SpriteFrames.new()
		frames.add_animation("idle")
		frames.set_animation_loop("idle", true)
		frames.set_animation_speed("idle", 2.0)
		frames.add_frame("idle", f1)
		frames.add_frame("idle", f2)
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = frames
		anim.animation = "idle"
		anim.play("idle")
		anim.scale = Vector2(1.8, 1.8)   # 24px * 1.8 = ~43px ghost
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		anim.modulate = Color(ghost_col.r, ghost_col.g, ghost_col.b, 0.80)
		anim.centered = true
		ghost_root.add_child(anim)
		# Only show ghosts for current chapter (hide future chapters)
		var chapter_of_ghost : int = id / 3
		ghost_root.visible = (chapter_of_ghost <= GameState.current_chapter)

	# Ghost name label — faint italic, floats above tombstone
	var elite2 : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf") as FontFile
	var gname_lbl := Label.new()
	gname_lbl.text = g["name"]
	gname_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gname_lbl.size = Vector2(200, 18)
	gname_lbl.position = Vector2(-100, -(total_rows * sc) - 28.0)
	gname_lbl.add_theme_font_size_override("font_size", 9)
	gname_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.82, 0.65))
	gname_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if elite2: gname_lbl.add_theme_font_override("font", elite2)
	area.add_child(gname_lbl)
	return area

func _cr_area(area: Area2D, gc: Color) -> void:
	var r := ColorRect.new()
	r.size = Vector2(70, 90); r.position = Vector2(-35, -90)
	r.color = gc; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(r)

func _make_clue_item(ghost_id: int, cx: float) -> Area2D:
	var root := Area2D.new()
	root.set_script(load("res://scripts/clue_click.gd"))
	root.set("clue_id", ghost_id)
	root.position = Vector2(cx, CLUE_Y)  # CLUE_Y = 462 = player chin height
	root.set_meta("clue_id", ghost_id)
	root.collision_layer = 1
	root.collision_mask  = 1
	root.input_pickable  = true
	var col := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(28, 28)
	col.shape = box
	root.add_child(col)

	# Main scroll orb
	var gc : Color = GameState.ghosts[ghost_id]["glow_color"]
	var orb := ColorRect.new()
	orb.color = Color(gc.r, gc.g, gc.b, 0.75)
	orb.size = Vector2(10, 10); orb.position = Vector2(-5, -5)
	orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(orb)
	var lbl := Label.new()
	lbl.text = "📜"; lbl.add_theme_font_size_override("font_size", 14)
	lbl.position = Vector2(-8, -22)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lbl)

	# Scattered petals around the clue — more of them, random positions
	var petal_offsets := [
		Vector2(-22, 8), Vector2(18, 6), Vector2(-14, 14), Vector2(20, -4),
		Vector2(-28, 2), Vector2(12, 16), Vector2(-8, 18), Vector2(24, 10),
		Vector2(-18, -2), Vector2(16, -6),
	]
	for off in petal_offsets:
		var petal := ColorRect.new()
		var psize := randf_range(3.0, 6.0)
		petal.size = Vector2(psize, psize)
		petal.position = off + Vector2(randf_range(-4,4), randf_range(-4,4))
		petal.color = Color(
			gc.r * 0.8 + randf_range(0, 0.3),
			gc.g * 0.5 + randf_range(0, 0.2),
			gc.b * 0.9 + randf_range(0, 0.2),
			randf_range(0.5, 0.85)
		)
		petal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(petal)

	return root

func _make_letter_piece(piece_idx: int, cx: float) -> Area2D:
	# A torn half of Clara's letter — glows amber, uses envelope emoji
	var root := Area2D.new()
	root.set_meta("letter_piece_idx", piece_idx)
	root.position = Vector2(cx, CLUE_Y - 8.0)
	root.collision_layer = 1
	root.collision_mask  = 1
	root.input_pickable  = true
	var col := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(28, 28)
	col.shape = box
	root.add_child(col)
	# Visual: torn paper amber glow
	var orb := ColorRect.new()
	orb.color = Color(0.85, 0.62, 0.12, 0.70)
	orb.size = Vector2(12, 12)
	orb.position = Vector2(-6, -6)
	orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(orb)
	var lbl := Label.new()
	lbl.text = "✉" if piece_idx == 0 else "📄"
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.position = Vector2(-9, -24)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lbl)
	# Torn edge particles
	for _pi in 6:
		var p := ColorRect.new()
		var ps := randf_range(2.5, 5.0)
		p.size = Vector2(ps, ps)
		p.position = Vector2(randf_range(-18, 18), randf_range(-4, 12))
		p.color = Color(0.88, 0.72, 0.28, randf_range(0.4, 0.75))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(p)
	# Walk-through auto-collect
	root.connect("area_entered", func(area: Area2D):
		if GameState.letter_pieces_found[piece_idx]: return
		if not area.get_parent().is_in_group("player"): return
		_collect_letter_piece(root, piece_idx)
	)
	# Click to collect
	root.connect("input_event", func(_vp, event, _shape):
		if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			return
		if GameState.letter_pieces_found[piece_idx]: return
		_collect_letter_piece(root, piece_idx)
	)
	root.connect("mouse_entered", func():
		if not GameState.letter_pieces_found[piece_idx]:
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	)
	root.connect("mouse_exited", func():
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	)
	return root

func _collect_letter_piece(root: Area2D, piece_idx: int) -> void:
	if GameState.letter_pieces_found[piece_idx]: return
	AudioManager.play("clue")
	GameState.find_letter_piece(piece_idx)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	# Fade out smoothly
	var tw : Tween = create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): root.input_pickable = false)
	var msg : String
	if piece_idx == 0:
		msg = "✉  You found half of a torn letter. Clara's handwriting. '...must not reach the sol...'"
	else:
		msg = "📄  The other half: '...icitor on the 14th. Harwick will not ask questions.'"
	show_locked_hint(msg)
	if GameState.letter_assembled:
		await get_tree().create_timer(2.5).timeout
		show_locked_hint("📜  The letter is complete. You know what Clara did. Find her grave.")


func _init_rain() -> void:
	for _ri in 180:
		var d := ColorRect.new()
		d.size = Vector2(1, randf_range(12, 28))
		d.color = Color(0.55, 0.70, 0.95, randf_range(0.25, 0.55))
		d.position = Vector2(randf_range(0, WORLD_W), randf_range(-60, VH))
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(d)
		_raindrops.append({"n": d, "vy": randf_range(480, 720), "vx": randf_range(-30, -10)})

func _init_fog() -> void:
	for _fi in 22:
		var f := ColorRect.new()
		f.size = Vector2(randf_range(300, 700), randf_range(50, 120))
		f.position = Vector2(randf_range(-250, WORLD_W), randf_range(320, 570))
		f.color = Color(0.75, 0.75, 0.78, randf_range(0.08, 0.18))
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(f)
		_fog_rects.append({"n": f, "t": randf_range(0, TAU), "spd": randf_range(6, 22)})

func _init_wisps() -> void:
	# Soft circular wisps — layered squares faking a radial glow
	for _wi in 18:
		var wx  : float = randf_range(0, WORLD_W)
		var wy  : float = randf_range(160, GROUND_Y - 100)
		var wsz : float = randf_range(12.0, 22.0)   # bigger core: 12-22px
		var glow_col : Color = Color(
			0.50 + randf_range(0, 0.30),
			0.72 + randf_range(0, 0.20),
			0.88 + randf_range(0, 0.12),
			randf_range(0.55, 0.80)   # brighter opacity
		)
		var anchor : Node2D = Node2D.new()
		anchor.position = Vector2(wx, wy)
		anchor.z_index = 4
		add_child(anchor)
		# 5 layers: outermost faint → innermost bright
		var lsz0 : float = wsz * 5.0
		var lsz1 : float = wsz * 3.5
		var lsz2 : float = wsz * 2.2
		var lsz3 : float = wsz * 1.3
		var lsz4 : float = wsz * 0.6
		var la0  : float = glow_col.a * 0.10
		var la1  : float = glow_col.a * 0.20
		var la2  : float = glow_col.a * 0.38
		var la3  : float = glow_col.a * 0.62
		var la4  : float = glow_col.a * 0.90
		for layer_data in [[lsz0,la0],[lsz1,la1],[lsz2,la2],[lsz3,la3],[lsz4,la4]]:
			var lsz : float = float(layer_data[0])
			var la  : float = float(layer_data[1])
			var rect : ColorRect = ColorRect.new()
			rect.size     = Vector2(lsz, lsz)
			rect.position = Vector2(-lsz * 0.5, -lsz * 0.5)
			rect.color    = Color(glow_col.r, glow_col.g, glow_col.b, la)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			anchor.add_child(rect)
		_wisps.append({
			"n":      anchor,
			"g":      null,
			"spd_x":  randf_range(10.0, 24.0),
			"spd_y":  randf_range(-6.0, 6.0),
			"t":      randf_range(0, TAU),
			"base_a": glow_col.a,
			"wsz":    wsz
		})

func _on_ghost_wrong(_id: int) -> void:
	# Screen shake — quick horizontal jolt
	var original_x := position.x
	var tw := create_tween()
	tw.tween_property(self, "position:x", original_x - 6.0, 0.04)
	tw.tween_property(self, "position:x", original_x + 6.0, 0.04)
	tw.tween_property(self, "position:x", original_x - 4.0, 0.03)
	tw.tween_property(self, "position:x", original_x + 4.0, 0.03)
	tw.tween_property(self, "position:x", original_x, 0.04)



func _mk_sb(bg: Color, brd: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = brd
	s.set_border_width_all(2)
	s.set_corner_radius_all(2)
	return s

func _cr(pos: Vector2, sz: Vector2, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos; r.size = sz; r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r); return r

func _lbl(txt:String,x:float,y:float,w:float,h:float,fs:int,col:Color,centred:bool)->Label:
	var l := Label.new()
	l.text=txt; l.position=Vector2(x,y); l.size=Vector2(w,h)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",col)
	if centred: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	add_child(l); return l

var _paused          : bool = false
var _pause_overlay   : CanvasLayer = null
var _ghost_pulse_t   : float = 0.0   # drives Mystic color pulsing per ghost
var _ghost_ditch_t   : Array = []    # individual patience timers per ghost (seconds remaining)
var _ghost_ditched   : Array = []    # bool per ghost — has this ghost ditched?

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if _game_over: return
			if _casebook_open:
				_close_casebook()
				return
			if _paused:
				_close_pause()
			else:
				_open_pause()

func _open_pause() -> void:
	if _paused: return
	_paused = true
	get_tree().call_group("player", "lock")
	get_tree().call_group("ghost_panel", "hide_panel")

	var elite : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")
	var frak  : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")

	_pause_overlay = CanvasLayer.new()
	_pause_overlay.layer = 30
	add_child(_pause_overlay)   # add to self — CanvasLayer ignores parent transform

	# dim backdrop
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.size  = Vector2(1152, 648)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(dim)

	# panel
	var panel := ColorRect.new()
	panel.color    = Color(0.06, 0.04, 0.02, 0.96)
	panel.size     = Vector2(380, 280)
	panel.position = Vector2(386, 184)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(panel)

	# border lines
	for bdata in [[Vector2(386,184),Vector2(380,2)],[Vector2(386,460),Vector2(380,2)],
				  [Vector2(386,184),Vector2(2,276)],[Vector2(764,184),Vector2(2,276)]]:
		var bl := ColorRect.new()
		bl.position = bdata[0]; bl.size = bdata[1]
		bl.color = Color(0.38, 0.26, 0.10, 0.85)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pause_overlay.add_child(bl)

	var title_lbl := Label.new()
	title_lbl.text = "— Paused —"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.size = Vector2(380, 50)
	title_lbl.position = Vector2(386, 210)
	title_lbl.add_theme_font_size_override("font_size", 28)
	title_lbl.add_theme_color_override("font_color", Color(0.85, 0.72, 0.42))
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frak: title_lbl.add_theme_font_override("font", frak)
	_pause_overlay.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "press Esc to resume"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.size = Vector2(380, 24)
	sub_lbl.position = Vector2(386, 256)
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", Color(0.42, 0.35, 0.22))
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if elite: sub_lbl.add_theme_font_override("font", elite)
	_pause_overlay.add_child(sub_lbl)

	# ── shared button style — black/white gothic ────────────────────────────
	var sty_n : StyleBoxFlat = _mk_sb(Color(0.06,0.06,0.06,0.95), Color(0.80,0.80,0.80))
	var sty_h : StyleBoxFlat = _mk_sb(Color(0.18,0.18,0.18,0.98), Color(1.00,1.00,1.00))

	# Resume button
	var resume_btn := Button.new()
	resume_btn.text = "▶  Resume"
	resume_btn.size = Vector2(210, 48)
	resume_btn.position = Vector2(471, 304)
	resume_btn.add_theme_stylebox_override("normal",  sty_n)
	resume_btn.add_theme_stylebox_override("hover",   sty_h)
	resume_btn.add_theme_stylebox_override("pressed", sty_n)
	resume_btn.add_theme_color_override("font_color",       Color(0.85, 0.85, 0.85))
	resume_btn.add_theme_color_override("font_hover_color", Color(1.00, 1.00, 1.00))
	resume_btn.add_theme_font_size_override("font_size", 17)
	if frak: resume_btn.add_theme_font_override("font", frak)
	resume_btn.pressed.connect(func(): _close_pause())
	_pause_overlay.add_child(resume_btn)

	# Give Up button
	var give_up_btn := Button.new()
	give_up_btn.text = "← Give Up"
	give_up_btn.size = Vector2(210, 48)
	give_up_btn.position = Vector2(471, 368)
	give_up_btn.add_theme_stylebox_override("normal",  sty_n.duplicate())
	give_up_btn.add_theme_stylebox_override("hover",   sty_h.duplicate())
	give_up_btn.add_theme_stylebox_override("pressed", sty_n.duplicate())
	give_up_btn.add_theme_color_override("font_color",       Color(0.72, 0.72, 0.72))
	give_up_btn.add_theme_color_override("font_hover_color", Color(1.00, 1.00, 1.00))
	give_up_btn.add_theme_font_size_override("font_size", 17)
	if frak: give_up_btn.add_theme_font_override("font", frak)
	give_up_btn.pressed.connect(func():
		GameState.reset()
		get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
	)
	_pause_overlay.add_child(give_up_btn)

func _close_pause() -> void:
	if not _paused: return
	_paused = false
	if is_instance_valid(_pause_overlay):
		_pause_overlay.queue_free()
		_pause_overlay = null
	get_tree().call_group("player", "unlock")

func _process(delta: float) -> void:
	if _player:
		var target_x: float = _player.position.x - VW * 0.4
		target_x = clamp(target_x, 0, WORLD_W - VW)
		_camera_x = lerp(_camera_x, target_x, delta * 5.0)
		position.x = -_camera_x
		if _hint_lbl:
			_hint_lbl.position = Vector2(_camera_x + 150, 5)
		if _progress_lbl:
			_progress_lbl.position = Vector2(_camera_x + 14, 10)
		if _progress_bar:
			_progress_bar.position = Vector2(_camera_x + 14, 34)
		var seg_w2 : float = 28.0
		for si2 in _progress_segs.size():
			if is_instance_valid(_progress_segs[si2]):
				_progress_segs[si2].position = Vector2(_camera_x + 14 + si2 * seg_w2, 34)
		if _rest_lbl:
			_rest_lbl.position = Vector2(_camera_x + 14, 72)
		if _rest_bar:
			_rest_bar.position = Vector2(_camera_x + 14, 84)
		if _rest_fill:
			_rest_fill.position = Vector2(_camera_x + 14, 84)
		# Moon HUD tracks camera — top-centre
		var moon_cx : float = _camera_x + VW * 0.5 - 60
		if _moon_lbl:
			_moon_lbl.position = Vector2(moon_cx, 8)
		if _moon_time_lbl:
			_moon_time_lbl.position = Vector2(moon_cx, 46)
		var nl : Node = get_node_or_null("PlayerNameLbl")
		if nl: nl.position = Vector2(_camera_x + 14, 44)
		if is_instance_valid(_crack_overlay):
			_crack_overlay.position.x = _camera_x
		if _casebook_btn:
			_casebook_btn.position = Vector2(_camera_x + VW - 148, 10)

	# ── TIMER tick ────────────────────────────────────────────────────────
	if not _game_over and not GameState.solved.all(func(s): return s):
		_time_left -= delta
		_time_left = max(_time_left, 0.0)
		var tl_int : int = int(_time_left)
		var mins : int = tl_int / 60
		var secs : int = tl_int % 60
		var pct  : float = _time_left / TOTAL_TIME

		# Timer label
		# Moon phase: 🌕 full → 🌖 → 🌗 → 🌘 → 🌑 new (dawn)
		# pct 1.0=full moon (game start), 0.0=new moon (dawn, time up)
		if _moon_lbl:
			var moon_phase : String
			if pct > 0.85:
				moon_phase = "🌕"
			elif pct > 0.65:
				moon_phase = "🌖"
			elif pct > 0.45:
				moon_phase = "🌗"
			elif pct > 0.20:
				moon_phase = "🌘"
			else:
				moon_phase = "🌑"
			_moon_lbl.text = moon_phase
			# Gently fade moon as dawn approaches
			_moon_lbl.modulate.a = 0.55 + pct * 0.45
		# Time text: MM:SS, colour shifts blue→amber→red
		if _moon_time_lbl:
			_moon_time_lbl.text = "%02d:%02d" % [mins, secs]
			var r2 : float = clamp((1.0 - pct) * 2.0, 0.0, 1.0)
			var g2 : float = clamp(pct * 1.2, 0.0, 1.0)
			_moon_time_lbl.add_theme_color_override("font_color",
				Color(0.55 + r2 * 0.45, 0.60 + g2 * 0.20, 1.0 - r2 * 0.55))
		# Heartbeat pulse on both when < 60s
		if _time_left < 60.0:
			var pulse_a : float = 0.70 + sin(Time.get_ticks_msec() * 0.010) * 0.30
			if _moon_lbl:      _moon_lbl.modulate.a      = pulse_a
			if _moon_time_lbl: _moon_time_lbl.modulate.a = pulse_a

		# ── Dawn transition: starts at 50% time remaining ─────────────────
		if pct <= 0.5:
			var dawn_pct : float = (0.5 - pct) / 0.5   # 0→1 as time runs out
			# Fade day sky in
			for sky in _sky_nodes:
				if is_instance_valid(sky):
					sky.modulate.a = min(1.0, dawn_pct * 1.5)
			# Clouds drift in and become visible
			for cl in _cloud_nodes:
				if is_instance_valid(cl["node"]):
					cl["node"].modulate.a = dawn_pct * 0.85
					cl["node"].position.x += cl["spd"] * delta
					if cl["node"].position.x > WORLD_W + 300:
						cl["node"].position.x = -200

		# ── Ghost give-up + Mystic soul-state color with urgency pulse ────────
		if pct < 0.5:
			var give_up_alpha : float = pct / 0.5
			var player_x : float = _player.position.x if _player else 0.0
			var nearest_unsolved_id : int = -1
			var nearest_dist : float = 999999.0
			for area in _grave_areas:
				if not is_instance_valid(area): continue
				var gid : int = area.get("ghost_id")
				if GameState.solved[gid]: continue
				var dist : float = abs(area.position.x - player_x)
				if dist < nearest_dist:
					nearest_dist = dist
					nearest_unsolved_id = gid

			# Pulse speed: calm = slow (0.6), anxious = medium (1.8), tempted = fast (4.0)
			var pulse_speed : float = 0.6 if pct > 0.6 else (1.8 if pct > 0.3 else 4.0)
			_ghost_pulse_t += delta * pulse_speed

			for area in _grave_areas:
				if not is_instance_valid(area): continue
				var gid : int = area.get("ghost_id")
				if GameState.solved[gid]: continue
				for child in area.get_children():
					if child.get_script() and child.get_script().resource_path.contains("ghost_float"):
						if GameState.player_avatar == 1 and gid < _ghost_ditch_t.size():
							var max_t2 : float = TOTAL_TIME * (0.40 + float(GameState.ghosts[gid].get("patience", 0.5)) * 0.55)
							var ghost_pct : float = clamp(_ghost_ditch_t[gid] / max_t2, 0.0, 1.0)
							var pulse : float = (sin(_ghost_pulse_t + float(gid) * 1.3) * 0.5 + 0.5)
							var tint : Color
							if ghost_pct > 0.6:
								tint = Color(0.60 + pulse * 0.10, 1.00, 0.65 + pulse * 0.10)
							elif ghost_pct > 0.3:
								tint = Color(0.50 + pulse * 0.10, 0.65 + pulse * 0.15, 1.00)
							else:
								tint = Color(1.00, 0.35 + pulse * 0.25, 0.35 + pulse * 0.15)
							child.modulate = tint
						else:
							child.modulate = Color.WHITE
						if pct < 0.2:
							child.modulate.a = 1.0 if gid == nearest_unsolved_id else 0.05
						else:
							child.modulate.a = lerp(0.25, 1.0, give_up_alpha)
		else:
			# Full time remaining — restore all unsolved ghosts to fully visible
			for area in _grave_areas:
				if not is_instance_valid(area): continue
				var gid : int = area.get("ghost_id")
				if GameState.solved[gid] or _ghost_ditched[gid]: continue
				for child in area.get_children():
					if child.get_script() and child.get_script().resource_path.contains("ghost_float"):
						# Even in early game, Mystic sees patience state via color
						if GameState.player_avatar == 1 and gid < _ghost_ditch_t.size():
							var max_t : float = TOTAL_TIME * (0.40 + float(GameState.ghosts[gid].get("patience", 0.5)) * 0.55)
							var ghost_pct : float = clamp(_ghost_ditch_t[gid] / max_t, 0.0, 1.0)
							if ghost_pct > 0.6:
								child.modulate = Color(0.60, 1.00, 0.68)   # green calm
							elif ghost_pct > 0.3:
								child.modulate = Color(0.55, 0.70, 1.00)   # blue anxious
							else:
								child.modulate = Color(1.00, 0.38, 0.38)   # red tempted
						else:
							child.modulate = Color.WHITE

		if _time_left <= 0.0:
			_game_over = true
			# Mark all remaining unsolved ghosts as missed in progress bar
			for mid in GameState.ghosts.size():
				if not GameState.solved[mid] and not _ghost_ditched[mid]:
					_mark_missed(mid)
			_trigger_game_over()

		# ── Per-ghost patience countdown — restlessness accelerates ditching ──
		for gid in GameState.ghosts.size():
			if GameState.solved[gid] or _ghost_ditched[gid]: continue
			var chapter_of_ghost : int = gid / 3
			if chapter_of_ghost > GameState.current_chapter: continue
			# Restlessness multiplier: 1.0 at rest=0, up to 3.0 at rest=1.0
			var rest_mult : float = 1.0 + GameState.restlessness * 2.0
			_ghost_ditch_t[gid] -= delta * rest_mult
			if _ghost_ditch_t[gid] <= 0.0:
				_ghost_ditched[gid] = true
				_mark_missed(gid)
				# Reason: patience ran out (natural) vs restlessness accelerated
				var ditch_reason : String = "restlessness" if GameState.restlessness > 0.5 else "patience"
				GameState.mark_ditched(gid, ditch_reason)
				_play_ditch_animation(gid)

	# Parallax
	for pl in _parallax_bg:
		if is_instance_valid(pl["node"]):
			pl["node"].position.x = pl["base_x"] + _camera_x * (1.0 - pl["factor"])

	# Wind sway
	for sw in _sway_nodes:
		if is_instance_valid(sw["node"]):
			sw["t"] += delta * sw["speed"]
			sw["node"].scale.x = sw["base_sx"] + sin(sw["t"]) * sw["amp"]

	for s in _stars:
		s["t"] += delta * 1.1
		s["n"].color.a = s["a"] * (0.5 + sin(s["t"]) * 0.5)
	for d in _raindrops:
		d["n"].position.y += d["vy"] * delta
		d["n"].position.x += d["vx"] * delta
		if d["n"].position.y > VH + 10:
			d["n"].position.y = randf_range(-30, 0)
			d["n"].position.x = randf_range(0, WORLD_W + 80)
	for f in _fog_rects:
		f["t"] += delta * 0.35
		f["n"].position.x += f["spd"] * delta
		f["n"].modulate.a = 0.45 + sin(f["t"]) * 0.55
		if f["n"].position.x > WORLD_W + 200: f["n"].position.x = -600
	# Wisp drift — anchor is Node2D, children are layered ColorRects
	for wi in _wisps:
		wi["t"] += delta * 0.45
		var pulse : float = 0.45 + sin(wi["t"] * 1.2) * 0.55
		var wnode : Node2D = wi["n"] as Node2D
		if not is_instance_valid(wnode): continue
		wnode.position.x += float(wi["spd_x"]) * delta
		wnode.position.y += sin(wi["t"] * 0.7) * float(wi["spd_y"]) * delta
		# Pulse all child layer alphas — match init brightness
		var base_alphas : Array[float] = [0.10, 0.20, 0.38, 0.62, 0.90]
		var anchor_node : Node2D = wi["n"] as Node2D
		if not is_instance_valid(anchor_node): continue
		var children : Array[Node] = anchor_node.get_children()
		for ci in children.size():
			if ci < base_alphas.size() and is_instance_valid(children[ci]):
				var cr : ColorRect = children[ci] as ColorRect
				if cr: cr.color.a = base_alphas[ci] * float(wi["base_a"]) * pulse
		# Wrap around world
		if wnode.position.x > WORLD_W + 80:
			wnode.position = Vector2(randf_range(-80, -10), randf_range(160, GROUND_Y - 100))
	if _flash != null:
		_flash_t -= delta
		if _flash_t <= 0:
			_do_lightning(); _flash_t = randf_range(2.0, 6.0)
	if _hint_t > 0:
		_hint_t -= delta
		if _hint_t <= 0 and _hint_lbl != null:
			create_tween().tween_property(_hint_lbl, "modulate:a", 0.0, 0.9)
	# Candle flicker
	_flicker_t += delta
	for can in _candles:
		if is_instance_valid(can):
			can.modulate.a = 0.75 + sin(_flicker_t * randf_range(8.0, 14.0)) * 0.25
	# Clue bob
	for ci in _clue_items:
		if is_instance_valid(ci):
			var cid : int = ci.get_meta("clue_id", -1)
			if cid >= 0 and GameState.clues_found[cid]:
				ci.visible = false
			else:
				ci.position.y = CLUE_Y + sin(Time.get_ticks_msec() * 0.002 + ci.position.x) * 4.0
	# Letter piece bob — amber glow, faster wobble to distinguish from clue scrolls
	for lp in _letter_pieces:
		if is_instance_valid(lp):
			var pidx : int = lp.get_meta("letter_piece_idx", -1)
			if pidx >= 0 and GameState.letter_pieces_found[pidx]:
				lp.visible = false
			else:
				lp.position.y = (CLUE_Y - 8.0) + sin(Time.get_ticks_msec() * 0.003 + lp.position.x * 0.5) * 5.0
				# Pulse amber orb brightness
				if lp.get_child_count() > 0 and lp.get_child(0) is ColorRect:
					var pulse : float = 0.55 + sin(Time.get_ticks_msec() * 0.004 + lp.position.x) * 0.45
					(lp.get_child(0) as ColorRect).modulate.a = pulse
	# Harwick/Clara locked-grave dim: fade ghost to dark if locked
	for area in _grave_areas:
		if not is_instance_valid(area): continue
		var gid2 : int = area.get("ghost_id")
		if gid2 == 1 or gid2 == 2:
			var is_unlocked : bool = GameState.is_ghost_unlocked(gid2)
			for child in area.get_children():
				if child.get_script() and child.get_script().resource_path.contains("ghost_float"):
					if not is_unlocked:
						child.modulate = Color(0.25, 0.25, 0.28, 0.45)
					elif not GameState.solved[gid2]:
						# Unlocked — restore to white (ghost pulse logic above handles colors)
						if child.modulate.a < 0.6:
							child.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _on_ghost_opened(id: int) -> void:
	# Close casebook if open so ghost panel has focus
	if _casebook_open: _close_casebook()
	if _player: _player.lock()
	# Check restlessness tolerance — if player's restlessness exceeds this ghost's threshold, ditch immediately
	if id >= 0 and id < GameState.ghosts.size() and not GameState.solved[id] and not _ghost_ditched[id]:
		var tol : float = float(GameState.ghosts[id].get("rest_tolerance", 1.0))
		if GameState.restlessness >= tol:
			# Ghost is fed up — close panel immediately and ditch
			await get_tree().process_frame
			get_tree().call_group("ghost_panel", "force_close_if", id)
			if _player: _player.unlock()
			_ghost_ditched[id] = true
			_mark_missed(id)
			_play_ditch_animation(id)
			GameState.mark_ditched(id, "restlessness")

func _on_all_resolved_early() -> void:
	# Fires when all 9 ghosts are solved OR ditched before the timer hits 0
	if _game_over: return
	_game_over = true
	get_tree().call_group("ghost_panel", "hide_panel")
	if _player: _player.lock()

	var solved_count   : int = GameState.get_solved_count()
	var rest_ditched   : int = GameState.get_rest_ditched_count()
	var total_ditched  : int = GameState.get_ditched_count()

	await get_tree().create_timer(1.5).timeout

	if solved_count == 0:
		# ── CASE 1: Nobody saved, all fled ──────────────────────────────────
		# Same as full curse screen — restlessness drove everyone away
		_show_curse_ending()
	elif solved_count <= 4:
		if rest_ditched >= total_ditched / 2:
			# ── CASE 2a: Few saved, majority left due to restlessness ─────────
			_show_curse_ending()
		else:
			# ── CASE 2b: Few saved, ghosts left due to patience/time ──────────
			_show_gave_up_ending(solved_count)
	else:
		# ── CASE 3: 5+ saved, rest left — hopeful ending ──────────────────
		_show_hopeful_early_ending(solved_count)

func _show_curse_ending() -> void:
	# Reuse existing restlessness max screen
	_on_restlessness_maxed()

func _show_gave_up_ending(solved_count: int) -> void:
	var frak  : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")
	var elite : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")

	var ov := CanvasLayer.new()
	ov.layer = 32
	add_child(ov)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.05, 0.0)   # deep dark purple-black
	bg.size  = Vector2(1152, 648)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(bg)

	var tw_bg : Tween = create_tween()
	tw_bg.tween_property(bg, "color:a", 0.96, 2.2)
	await tw_bg.finished

	var labels_data : Array = [
		["They Gave Up On You", 130, 36, Color(0.65, 0.62, 0.80), frak],
		["They waited. You weren't ready. They stopped believing.", 230, 15, Color(0.50, 0.47, 0.62), elite],
		["Some souls cannot wait forever for the living to listen.", 276, 12, Color(0.38, 0.36, 0.48), elite],
		[str(solved_count) + " of 9 heard  ·  " + GameState.player_name, 370, 12, Color(0.35, 0.33, 0.44), elite],
	]

	for ld in labels_data:
		var lbl := Label.new()
		lbl.text = ld[0]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.size = Vector2(900, 50)
		lbl.position = Vector2(126, ld[1])
		lbl.add_theme_font_size_override("font_size", ld[2])
		lbl.add_theme_color_override("font_color", ld[3])
		lbl.modulate.a = 0.0
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ld[4]: lbl.add_theme_font_override("font", ld[4])
		ov.add_child(lbl)
		var tw : Tween = create_tween()
		tw.tween_property(lbl, "modulate:a", 1.0, 1.2)
		await get_tree().create_timer(0.9).timeout

	await get_tree().create_timer(0.8).timeout
	_add_end_buttons(ov, frak, Color(0.18, 0.16, 0.24), Color(0.55, 0.50, 0.75))

func _show_hopeful_early_ending(solved_count: int) -> void:
	var frak  : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")
	var elite : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")

	var ov := CanvasLayer.new()
	ov.layer = 32
	add_child(ov)

	var bg := ColorRect.new()
	bg.color = Color(0.82, 0.72, 0.48, 0.0)   # warm dawn amber
	bg.size  = Vector2(1152, 648)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(bg)

	var tw_bg : Tween = create_tween()
	tw_bg.tween_property(bg, "color:a", 0.92, 2.0)
	await tw_bg.finished

	var labels_data : Array = [
		["Dawn Breaks Too Soon", 140, 34, Color(0.12, 0.08, 0.04), frak],
		["Some still linger — their truths unspoken.", 230, 15, Color(0.22, 0.15, 0.08), elite],
		["But those you heard? They rest easy now.", 272, 13, Color(0.28, 0.20, 0.10), elite],
		["The graveyard believes you could have reached them all.", 314, 12, Color(0.32, 0.24, 0.12), elite],
		[str(solved_count) + " of 9 souls laid to rest  ·  " + GameState.player_name, 370, 12, Color(0.28, 0.20, 0.10), elite],
	]

	for ld in labels_data:
		var lbl := Label.new()
		lbl.text = ld[0]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.size = Vector2(900, 50)
		lbl.position = Vector2(126, ld[1])
		lbl.add_theme_font_size_override("font_size", ld[2])
		lbl.add_theme_color_override("font_color", ld[3])
		lbl.modulate.a = 0.0
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ld[4]: lbl.add_theme_font_override("font", ld[4])
		ov.add_child(lbl)
		var tw : Tween = create_tween()
		tw.tween_property(lbl, "modulate:a", 1.0, 1.0)
		await get_tree().create_timer(0.8).timeout

	await get_tree().create_timer(0.8).timeout
	_add_end_buttons(ov, frak, Color(0.10, 0.07, 0.04), Color(0.42, 0.30, 0.14))

func _add_end_buttons(ov: CanvasLayer, frak: FontFile, bg_col: Color, brd_col: Color) -> void:
	var sn : StyleBoxFlat = _mk_sb(Color(bg_col.r,bg_col.g,bg_col.b,0.95), brd_col)
	var sh : StyleBoxFlat = _mk_sb(Color(bg_col.r+0.08,bg_col.g+0.06,bg_col.b+0.04,0.98), Color(brd_col.r+0.2,brd_col.g+0.15,brd_col.b+0.1))

	for bdata in [["← Give Up", 210], ["Try Again →", 720]]:
		var btn := Button.new()
		btn.text     = bdata[0]
		btn.size     = Vector2(220, 50)
		btn.position = Vector2(bdata[1], 490)
		btn.modulate.a = 0.0
		btn.add_theme_stylebox_override("normal",  sn.duplicate())
		btn.add_theme_stylebox_override("hover",   sh.duplicate())
		btn.add_theme_stylebox_override("pressed", sn.duplicate())
		btn.add_theme_color_override("font_color",       Color(0.82, 0.78, 0.70))
		btn.add_theme_color_override("font_hover_color", Color(1.00, 0.98, 0.90))
		btn.add_theme_font_size_override("font_size", 17)
		if frak: btn.add_theme_font_override("font", frak)
		var is_retry : bool = "Again" in bdata[0]
		if is_retry:
			var sav_av : int = GameState.player_avatar
			var sav_nm : String = GameState.player_name
			btn.pressed.connect(func():
				GameState.reset()
				GameState.player_avatar = sav_av
				GameState.player_name   = sav_nm
				GameState.skip_select   = true
				get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
			)
		else:
			btn.pressed.connect(func():
				GameState.reset()
				get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
			)
		ov.add_child(btn)
		create_tween().tween_property(btn, "modulate:a", 1.0, 0.8)

func _on_ghost_solved(_id: int) -> void:
	trigger_solve_effect(_id)
	_update_progress()

func _update_progress() -> void:
	var count : int = GameState.get_solved_count()
	var total : int = GameState.ghosts.size()
	if _progress_lbl:
		_progress_lbl.text = str(count) + " / " + str(total) + " souls at rest"
	# Rebuild segment colors: solved = green from left, missed = red from right, rest grey
	var solved_slots : int = count
	var missed_slots : int = _progress_missed
	for si in _progress_segs.size():
		if not is_instance_valid(_progress_segs[si]): continue
		if si < solved_slots:
			# Green — solved, animate flash
			_progress_segs[si].color = Color(0.25, 0.90, 0.42)
		elif si >= (total - missed_slots):
			# Red — timed out missed, from right
			_progress_segs[si].color = Color(0.88, 0.22, 0.22)
		else:
			_progress_segs[si].color = Color(0.18, 0.18, 0.22, 0.85)

func _mark_missed(id: int) -> void:
	if GameState.solved[id]: return
	_progress_missed += 1
	_update_progress()

func _play_ditch_animation(gid: int) -> void:
	if gid < 0 or gid >= _grave_areas.size(): return
	var area : Area2D = _grave_areas[gid]
	if not is_instance_valid(area): return

	# Notify GameState — triggers chapter check
	GameState.mark_ditched(gid)

	# Auto-close ghost panel if player is currently talking to this ghost
	get_tree().call_group("ghost_panel", "force_close_if", gid)

	var curse_pool : Array[String] = ["%!@#&!", "YOU'LL REGRET THIS!", "@#$%!", "FORGET IT!", "#@!%"]
	var curse_txt : String = curse_pool[randi() % curse_pool.size()]

	var aura := ColorRect.new()
	aura.color = Color(0.9, 0.1, 0.1, 0.0)
	aura.size  = Vector2(140, 200)
	aura.position = Vector2(-70, -200)
	aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(aura)

	var curse_lbl := Label.new()
	curse_lbl.text = curse_txt
	curse_lbl.add_theme_font_size_override("font_size", 14)
	curse_lbl.add_theme_color_override("font_color", Color(1.0, 0.2, 0.2))
	curse_lbl.position = Vector2(-40, -220)
	curse_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var elite_font : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")
	if elite_font: curse_lbl.add_theme_font_override("font", elite_font)
	area.add_child(curse_lbl)

	var tw_a : Tween = create_tween()
	tw_a.tween_property(aura, "color:a", 0.55, 0.15)
	await tw_a.finished
	var tw_a2 : Tween = create_tween()
	tw_a2.tween_property(aura, "color:a", 0.0, 0.7)

	var tw_c : Tween = create_tween().set_parallel(true)
	tw_c.tween_property(curse_lbl, "position:y", curse_lbl.position.y - 80.0, 1.2).set_trans(Tween.TRANS_SINE)
	tw_c.tween_property(curse_lbl, "modulate:a", 0.0, 1.2)

	for child in area.get_children():
		if child.get_script() and child.get_script().resource_path.contains("ghost_float"):
			var tw_g : Tween = create_tween().set_parallel(true)
			tw_g.tween_property(child, "position:y", child.position.y + 130.0, 1.6).set_trans(Tween.TRANS_SINE)
			tw_g.tween_property(child, "modulate:a", 0.0, 1.6)

	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(aura): aura.queue_free()
	if is_instance_valid(curse_lbl): curse_lbl.queue_free()

func _on_restlessness_maxed() -> void:
	if _game_over: return
	_game_over = true
	get_tree().call_group("ghost_panel", "hide_panel")
	if _player: _player.lock()

	await get_tree().create_timer(0.5).timeout

	var frak  : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")
	var elite : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")

	var ov := CanvasLayer.new()
	ov.layer = 32
	add_child(ov)

	# Blood-red background
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.0, 0.0, 0.0)
	bg.size  = Vector2(1152, 648)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(bg)
	var tw_bg : Tween = create_tween()
	tw_bg.tween_property(bg, "color:a", 0.97, 1.8)
	await tw_bg.finished

	var curse_lines : Array[String] = [
		"Thy insolence hath soured the very soil.",
		"They curse thee from beneath the earth.",
		"No soul shall speak to thee again this night.",
		"The graveyard remembers. The graveyard does not forgive.",
	]

	var title_lbl := Label.new()
	title_lbl.text = "The Spirits Have Cursed Thee"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.size = Vector2(1152, 80)
	title_lbl.position = Vector2(0, 140)
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", Color(0.90, 0.15, 0.15))
	title_lbl.modulate.a = 0.0
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frak: title_lbl.add_theme_font_override("font", frak)
	ov.add_child(title_lbl)

	var y_off : float = 240.0
	for line in curse_lines:
		var lbl := Label.new()
		lbl.text = line
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.size = Vector2(900, 40)
		lbl.position = Vector2(126, y_off)
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(0.70, 0.20, 0.20))
		lbl.modulate.a = 0.0
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if elite: lbl.add_theme_font_override("font", elite)
		ov.add_child(lbl)
		y_off += 36.0

	# Fade in title then lines
	var tw2 : Tween = create_tween()
	tw2.tween_property(title_lbl, "modulate:a", 1.0, 1.4)
	await tw2.finished

	for child in ov.get_children():
		if child is Label and child != title_lbl:
			var tw3 : Tween = create_tween()
			tw3.tween_property(child, "modulate:a", 1.0, 0.8)
			await get_tree().create_timer(0.5).timeout

	await get_tree().create_timer(1.0).timeout

	# Give Up / Try Again buttons (same black/white style)
	var sn : StyleBoxFlat = _mk_sb(Color(0.06,0.06,0.06,0.95), Color(0.75,0.15,0.15))
	var sh : StyleBoxFlat = _mk_sb(Color(0.18,0.06,0.06,0.98), Color(1.00,0.25,0.25))

	for bdata in [["← Give Up", 210], ["Try Again →", 720]]:
		var btn := Button.new()
		btn.text     = bdata[0]
		btn.size     = Vector2(220, 50)
		btn.position = Vector2(bdata[1], 490)
		btn.modulate.a = 0.0
		btn.add_theme_stylebox_override("normal",  sn.duplicate())
		btn.add_theme_stylebox_override("hover",   sh.duplicate())
		btn.add_theme_stylebox_override("pressed", sn.duplicate())
		btn.add_theme_color_override("font_color",       Color(0.80, 0.20, 0.20))
		btn.add_theme_color_override("font_hover_color", Color(1.00, 0.35, 0.35))
		btn.add_theme_font_size_override("font_size", 17)
		if frak: btn.add_theme_font_override("font", frak)
		var is_retry : bool = "Again" in bdata[0]
		if is_retry:
			var sav_av : int = GameState.player_avatar
			var sav_nm : String = GameState.player_name
			btn.pressed.connect(func():
				GameState.reset()
				GameState.player_avatar = sav_av
				GameState.player_name   = sav_nm
				GameState.skip_select   = true
				get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
			)
		else:
			btn.pressed.connect(func():
				GameState.reset()
				get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
			)
		ov.add_child(btn)
		create_tween().tween_property(btn, "modulate:a", 1.0, 0.8)

func _on_restlessness_changed(value: float) -> void:
	if not is_instance_valid(_rest_fill): return
	_rest_fill.size.x = value * 160.0
	if value < 0.5:
		_rest_fill.color = Color(0.80 + value * 0.3, 0.15, 0.15)
	else:
		_rest_fill.color = Color(1.00, 0.15 + (value - 0.5) * 0.7, 0.05)
	if _rest_lbl:
		var intensity : float = 0.55 + value * 0.45
		_rest_lbl.add_theme_color_override("font_color", Color(intensity, 0.18, 0.18))
	# Crack vignette — only kicks in above 75%
	if is_instance_valid(_crack_overlay):
		var crack_a : float = max(0.0, (value - 0.75) / 0.25) * 0.28
		_crack_overlay.color.a = crack_a

func _do_lightning() -> void:
	if not _flash: return
	# Visual flash only — audio handled by background music
	var tw : Tween = create_tween()
	tw.tween_property(_flash, "color:a", 0.55, 0.04)
	tw.tween_property(_flash, "color:a", 0.0,  0.10)
	tw.tween_property(_flash, "color:a", 0.38, 0.03)
	tw.tween_property(_flash, "color:a", 0.0,  0.28)

func show_locked_hint(msg: String) -> void:
	if not _hint_lbl: return
	_hint_lbl.text = msg
	_hint_t = 4.0
	create_tween().tween_property(_hint_lbl, "modulate:a", 1.0, 0.25)

func trigger_solve_effect(id: int) -> void:
	if id < 0 or id >= ALL_GRAVE_X.size(): return
	var pos : Vector2 = Vector2(ALL_GRAVE_X[id], GRAVE_Y - 100)
	var col : Color = GameState.ghosts[id]["glow_color"]
	var ptex  : Texture2D = load("res://assets/sprites/particles/magic.png")
	var ptex2 : Texture2D = load("res://assets/sprites/particles/magic2.png")
	var ptex3 : Texture2D = load("res://assets/sprites/particles/light.png")
	# Wave 1: burst outward — 48 particles, wide spread
	for _pi in 48:
		var p := Sprite2D.new()
		var chosen = [ptex, ptex2, ptex3][randi() % 3]
		if chosen: p.texture = chosen
		var sc := randf_range(0.06, 0.14)
		p.scale = Vector2(sc, sc)
		p.modulate = Color(
			clamp(col.r + randf_range(-0.1, 0.4), 0, 1),
			clamp(col.g + randf_range(-0.1, 0.4), 0, 1),
			clamp(col.b + randf_range(-0.1, 0.4), 0, 1), 1.0)
		p.position = pos + Vector2(randf_range(-20, 20), randf_range(-5, 5))
		add_child(p)
		var tw : Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", pos + Vector2(randf_range(-180, 180), randf_range(-340, -60)), randf_range(1.2, 3.0)).set_trans(Tween.TRANS_SINE)
		tw.tween_property(p, "modulate:a", 0.0, 2.4)
		tw.tween_property(p, "scale", Vector2(sc * 2.2, sc * 2.2), 1.8)
		tw.chain().tween_callback(p.queue_free)
	# Wave 2: rising column of light (delayed 0.2s)
	await get_tree().create_timer(0.2).timeout
	for _pi in 16:
		var p2 := ColorRect.new()
		p2.size = Vector2(randf_range(3, 7), randf_range(3, 7))
		p2.color = Color(col.r, col.g, col.b, 0.9)
		p2.position = pos + Vector2(randf_range(-40, 40), 0)
		p2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(p2)
		var tw2 : Tween = create_tween()
		tw2.set_parallel(true)
		tw2.tween_property(p2, "position:y", pos.y - randf_range(160, 320), randf_range(1.8, 3.2)).set_trans(Tween.TRANS_QUAD)
		tw2.tween_property(p2, "modulate:a", 0.0, 2.8)
		tw2.chain().tween_callback(p2.queue_free)

func _on_all_solved() -> void:
	_game_over = true   # stop timer
	get_tree().call_group("ghost_panel", "hide_panel")
	await get_tree().create_timer(1.5).timeout
	var ending : Node = get_tree().get_first_node_in_group("ending_sequence")
	if ending and ending.has_method("play"):
		ending.play()

func _trigger_game_over() -> void:
	# Count unsolved ghosts
	var unsolved : int = 0
	for s in GameState.solved:
		if not s: unsolved += 1

	get_tree().call_group("ghost_panel", "hide_panel")
	if _player: _player.lock()

	await get_tree().create_timer(1.2).timeout

	var frak : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")
	var elite: FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")

	var overlay := CanvasLayer.new()
	overlay.layer = 28
	add_child(overlay)   # add to self — CanvasLayer ignores parent transform

	var dawn_bg := ColorRect.new()
	dawn_bg.color = Color(0.85, 0.78, 0.55, 0.0)   # dawn amber
	dawn_bg.size = Vector2(1152, 648)
	dawn_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dawn_bg)

	var tw : Tween = create_tween()
	tw.tween_property(dawn_bg, "color:a", 0.92, 2.5)
	await tw.finished

	var title_text : String
	var sub_text   : String
	var sub2_text  : String

	if unsolved == 0:
		# All solved (shouldn't hit timer but just in case)
		title_text = "The Graveyard is Quiet"
		sub_text   = "Every soul found their truth before the sun rose."
		sub2_text  = "The dead rest easy. You gave them that."
	elif unsolved <= 4:
		title_text = "Dawn Breaks Too Soon"
		sub_text   = "Some still linger — their epitaphs unwritten, their truths unspoken."
		sub2_text  = "The graveyard waits for someone patient enough\nto hear what was left unsaid."
	else:
		title_text = "The Graveyard Wept at Dawn"
		sub_text   = "Too many voices, too little time. The graves grew cold in the morning light."
		sub2_text  = "They are not angry. Only forgotten.\nPerhaps another night, another soul will listen."

	var title_lbl := Label.new()
	title_lbl.text = title_text
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.size = Vector2(1152, 80)
	title_lbl.position = Vector2(0, 160)
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", Color(0.12, 0.08, 0.04))
	title_lbl.modulate.a = 0.0
	if frak: title_lbl.add_theme_font_override("font", frak)
	overlay.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = sub_text
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.size = Vector2(800, 60)
	sub_lbl.position = Vector2(176, 265)
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", Color(0.22, 0.15, 0.08))
	sub_lbl.modulate.a = 0.0
	if elite: sub_lbl.add_theme_font_override("font", elite)
	overlay.add_child(sub_lbl)

	var sub2_lbl := Label.new()
	sub2_lbl.text = sub2_text
	sub2_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub2_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub2_lbl.size = Vector2(800, 80)
	sub2_lbl.position = Vector2(176, 335)
	sub2_lbl.add_theme_font_size_override("font_size", 12)
	sub2_lbl.add_theme_color_override("font_color", Color(0.30, 0.22, 0.12))
	sub2_lbl.modulate.a = 0.0
	if elite: sub2_lbl.add_theme_font_override("font", elite)
	overlay.add_child(sub2_lbl)

	# Solved count line
	var solved_count : int = 9 - unsolved
	var score_lbl := Label.new()
	score_lbl.text = str(solved_count) + " of 9 souls laid to rest  ·  " + GameState.player_name
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_lbl.size = Vector2(1152, 30)
	score_lbl.position = Vector2(0, 430)
	score_lbl.add_theme_font_size_override("font_size", 12)
	score_lbl.add_theme_color_override("font_color", Color(0.28, 0.20, 0.10))
	score_lbl.modulate.a = 0.0
	if elite: score_lbl.add_theme_font_override("font", elite)
	overlay.add_child(score_lbl)

	var tw2 : Tween = create_tween()
	tw2.tween_property(title_lbl, "modulate:a", 1.0, 1.8)
	await tw2.finished
	var tw3 : Tween = create_tween().set_parallel(true)
	tw3.tween_property(sub_lbl, "modulate:a", 1.0, 1.4)
	tw3.tween_property(sub2_lbl, "modulate:a", 1.0, 1.6)
	tw3.tween_property(score_lbl, "modulate:a", 1.0, 2.0)
	await tw3.finished

	# ── Buttons: Give Up (left) and Try Again (right) — black/white gothic ──
	var esn : StyleBoxFlat = _mk_sb(Color(0.06,0.06,0.06,0.95), Color(0.85,0.85,0.85))
	var esh : StyleBoxFlat = _mk_sb(Color(0.18,0.18,0.18,0.98), Color(1.00,1.00,1.00))

	# Give Up — returns to character select
	var give_up_btn := Button.new()
	give_up_btn.text = "← Give Up"
	give_up_btn.size = Vector2(220, 50)
	give_up_btn.position = Vector2(210, 486)
	give_up_btn.modulate.a = 0.0
	give_up_btn.add_theme_stylebox_override("normal",  esn)
	give_up_btn.add_theme_stylebox_override("hover",   esh)
	give_up_btn.add_theme_stylebox_override("pressed", esn)
	give_up_btn.add_theme_color_override("font_color",       Color(0.80, 0.80, 0.80))
	give_up_btn.add_theme_color_override("font_hover_color", Color(1.00, 1.00, 1.00))
	give_up_btn.add_theme_font_size_override("font_size", 17)
	if frak: give_up_btn.add_theme_font_override("font", frak)
	give_up_btn.pressed.connect(func():
		GameState.reset()
		get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
	)
	overlay.add_child(give_up_btn)

	# Try Again — restart with same character
	var continue_btn := Button.new()
	continue_btn.text = "Try Again →"
	continue_btn.size = Vector2(220, 50)
	continue_btn.position = Vector2(718, 486)
	continue_btn.modulate.a = 0.0
	continue_btn.add_theme_stylebox_override("normal",  esn.duplicate())
	continue_btn.add_theme_stylebox_override("hover",   esh.duplicate())
	continue_btn.add_theme_stylebox_override("pressed", esn.duplicate())
	continue_btn.add_theme_color_override("font_color",       Color(0.80, 0.80, 0.80))
	continue_btn.add_theme_color_override("font_hover_color", Color(1.00, 1.00, 1.00))
	continue_btn.add_theme_font_size_override("font_size", 17)
	if frak: continue_btn.add_theme_font_override("font", frak)
	var saved_avatar : int = GameState.player_avatar
	var saved_name   : String = GameState.player_name
	continue_btn.pressed.connect(func():
		GameState.reset()
		GameState.player_avatar = saved_avatar
		GameState.player_name   = saved_name
		GameState.skip_select   = true
		get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
	)
	overlay.add_child(continue_btn)

	# Fade buttons in
	var tw4 : Tween = create_tween().set_parallel(true)
	tw4.tween_property(give_up_btn,  "modulate:a", 1.0, 1.0)
	tw4.tween_property(continue_btn, "modulate:a", 1.0, 1.0)
	await tw4.finished

func _toggle_casebook() -> void:
	if _casebook_open:
		_close_casebook()
	else:
		_open_casebook()

func _close_casebook() -> void:
	if not _casebook_open: return
	_casebook_open = false
	if is_instance_valid(_casebook_overlay):
		_casebook_overlay.queue_free()
		_casebook_overlay = null
	if _casebook_btn:
		_casebook_btn.text = "📖  Casebook"
	if not _paused:
		get_tree().call_group("player", "unlock")

func _open_casebook() -> void:
	if _casebook_open: return
	_casebook_open = true
	get_tree().call_group("player", "lock")
	if _casebook_btn:
		_casebook_btn.text = "✕  Close Book"

	var frak  : FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf")
	var elite : FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf")

	_casebook_overlay = CanvasLayer.new()
	_casebook_overlay.layer = 25
	add_child(_casebook_overlay)

	# Dark parchment background
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.04, 0.02, 0.97)
	bg.size  = Vector2(1152, 648)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_casebook_overlay.add_child(bg)

	# Parchment texture overlay (faint warm noise)
	var parch := ColorRect.new()
	parch.color = Color(0.55, 0.40, 0.18, 0.06)
	parch.size  = Vector2(1152, 648)
	parch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_casebook_overlay.add_child(parch)

	# Border lines
	for bdata in [
		[Vector2(32,32),   Vector2(1088,2)],
		[Vector2(32,614),  Vector2(1088,2)],
		[Vector2(32,32),   Vector2(2,584)],
		[Vector2(1118,32), Vector2(2,584)],
	]:
		var bl := ColorRect.new()
		bl.position = bdata[0]; bl.size = bdata[1]
		bl.color = Color(0.42, 0.28, 0.10, 0.70)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_casebook_overlay.add_child(bl)

	# Title
	var title := Label.new()
	title.text = "— The Casebook —"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1088, 48)
	title.position = Vector2(32, 42)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.88, 0.72, 0.38))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frak: title.add_theme_font_override("font", frak)
	_casebook_overlay.add_child(title)

	# Divider under title
	var div := ColorRect.new()
	div.color = Color(0.42, 0.28, 0.10, 0.50)
	div.size = Vector2(900, 1)
	div.position = Vector2(126, 92)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_casebook_overlay.add_child(div)

	# ── Ghost entries: 3 columns × 3 rows ─────────────────────────────────
	var col_w   : float = 330.0
	var col_gap : float = 20.0
	var start_x : float = 52.0
	var start_y : float = 104.0
	var row_h   : float = 158.0

	for i in GameState.ghosts.size():
		var g    : Dictionary = GameState.ghosts[i]
		var col  : int   = i % 3
		var row  : int   = i / 3
		var ex   : float = start_x + col * (col_w + col_gap)
		var ey   : float = start_y + row * row_h

		var is_solved  : bool = GameState.solved[i]
		var is_ditched : bool = GameState._ditched_ids.has(i)
		var chapter_of : int  = i / 3
		var is_locked  : bool = chapter_of > GameState.current_chapter

		# Entry background card
		var card := ColorRect.new()
		card.position = Vector2(ex, ey)
		card.size     = Vector2(col_w, row_h - 8)
		if is_solved:
			card.color = Color(0.08, 0.14, 0.08, 0.85)
		elif is_ditched:
			card.color = Color(0.14, 0.06, 0.06, 0.85)
		elif is_locked:
			card.color = Color(0.06, 0.06, 0.08, 0.70)
		else:
			card.color = Color(0.10, 0.08, 0.05, 0.85)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_casebook_overlay.add_child(card)

		# Card border
		var cb := ColorRect.new()
		cb.position = Vector2(ex, ey + row_h - 9)
		cb.size     = Vector2(col_w, 1)
		if is_solved:   cb.color = Color(0.25, 0.75, 0.35, 0.6)
		elif is_ditched: cb.color = Color(0.75, 0.20, 0.20, 0.6)
		else:            cb.color = Color(0.35, 0.24, 0.10, 0.4)
		cb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_casebook_overlay.add_child(cb)

		# Ghost name + emoji + status icon
		var status_icon : String
		if is_solved:        status_icon = "✦"
		elif is_ditched:     status_icon = "✗"
		elif is_locked:      status_icon = "🔒"
		else:                status_icon = "👁"

		var name_lbl := Label.new()
		name_lbl.text = status_icon + "  " + g.get("emoji","👻") + "  " + g["name"]
		name_lbl.position = Vector2(ex + 8, ey + 6)
		name_lbl.size = Vector2(col_w - 12, 24)
		name_lbl.add_theme_font_size_override("font_size", 12)
		if is_solved:        name_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.52))
		elif is_ditched:     name_lbl.add_theme_color_override("font_color", Color(0.75, 0.30, 0.30))
		elif is_locked:      name_lbl.add_theme_color_override("font_color", Color(0.35, 0.35, 0.40))
		else:                name_lbl.add_theme_color_override("font_color", Color(0.88, 0.80, 0.62))
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if elite: name_lbl.add_theme_font_override("font", elite)
		_casebook_overlay.add_child(name_lbl)

		# Title line
		var title_lbl := Label.new()
		var night_num : int = i / 3 + 1
		title_lbl.text = "Night " + str(night_num) + "  ·  " + g["title"]
		title_lbl.position = Vector2(ex + 8, ey + 24)
		title_lbl.size = Vector2(col_w - 12, 18)
		title_lbl.add_theme_font_size_override("font_size", 10)
		title_lbl.add_theme_color_override("font_color", Color(0.48, 0.38, 0.22))
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if elite: title_lbl.add_theme_font_override("font", elite)
		_casebook_overlay.add_child(title_lbl)

		# Clue / journal note
		var note_lbl := Label.new()
		if is_locked:
			note_lbl.text = "Not yet revealed."
		else:
			note_lbl.text = g["journal_clue"]
		note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note_lbl.position = Vector2(ex + 8, ey + 44)
		note_lbl.size = Vector2(col_w - 16, 62)
		note_lbl.add_theme_font_size_override("font_size", 10)
		if is_locked:
			note_lbl.add_theme_color_override("font_color", Color(0.28, 0.28, 0.32))
		else:
			note_lbl.add_theme_color_override("font_color", Color(0.72, 0.68, 0.58))
		note_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if elite: note_lbl.add_theme_font_override("font", elite)
		_casebook_overlay.add_child(note_lbl)

		# Answer line — only shown if solved
		if is_solved:
			var ans_lbl := Label.new()
			ans_lbl.text = "Epitaph: \"" + g["answer"] + "\""
			ans_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ans_lbl.position = Vector2(ex + 8, ey + 108)
			ans_lbl.size = Vector2(col_w - 16, 32)
			ans_lbl.add_theme_font_size_override("font_size", 9)
			ans_lbl.add_theme_color_override("font_color", Color(0.35, 0.75, 0.42))
			ans_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if elite: ans_lbl.add_theme_font_override("font", elite)
			_casebook_overlay.add_child(ans_lbl)
		elif is_ditched:
			var ditch_lbl := Label.new()
			ditch_lbl.text = "This soul could not wait."
			ditch_lbl.position = Vector2(ex + 8, ey + 108)
			ditch_lbl.size = Vector2(col_w - 16, 32)
			ditch_lbl.add_theme_font_size_override("font_size", 9)
			ditch_lbl.add_theme_color_override("font_color", Color(0.55, 0.22, 0.22))
			ditch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if elite: ditch_lbl.add_theme_font_override("font", elite)
			_casebook_overlay.add_child(ditch_lbl)

	# Mood row at bottom of each card — show current mood if known
	for i in GameState.ghosts.size():
		var g    : Dictionary = GameState.ghosts[i]
		var col  : int   = i % 3
		var row  : int   = i / 3
		var ex   : float = start_x + col * (col_w + col_gap)
		var ey   : float = start_y + row * row_h
		var chapter_of : int  = i / 3
		var is_locked  : bool = chapter_of > GameState.current_chapter
		var mood : String = GameState.ghost_mood[i]
		if not is_locked and mood != "neutral" and not GameState.solved[i] and not GameState._ditched_ids.has(i):
			var mood_icon : String
			match mood:
				"angry": mood_icon = "😤 Furious"
				"sad":   mood_icon = "😢 Sorrowful"
				"happy": mood_icon = "✨ At Peace"
				_:       mood_icon = ""
			if mood_icon != "":
				var mood_lbl := Label.new()
				mood_lbl.text = mood_icon
				mood_lbl.position = Vector2(ex + 8, ey + 126)
				mood_lbl.size = Vector2(col_w - 16, 18)
				mood_lbl.add_theme_font_size_override("font_size", 10)
				mood_lbl.add_theme_color_override("font_color", Color(0.75, 0.55, 0.25))
				mood_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if elite: mood_lbl.add_theme_font_override("font", elite)
				_casebook_overlay.add_child(mood_lbl)

	# Close button
	var close_btn := Button.new()
	close_btn.text = "✕  Close Casebook"
	close_btn.size = Vector2(220, 36)
	close_btn.position = Vector2(466, 600)
	close_btn.add_theme_font_size_override("font_size", 13)
	if frak: close_btn.add_theme_font_override("font", frak)
	close_btn.pressed.connect(_close_casebook)
	_casebook_overlay.add_child(close_btn)

func apply_avatar_abilities() -> void:
	var avatar : int = GameState.player_avatar
	match avatar:
		0: # Investigator — clues + letter auto-revealed, deduction pre-answered
			for i in GameState.ghosts.size():
				if not GameState.clues_found[i]:
					GameState.clues_found[i] = true
			for ci in _clue_items:
				if is_instance_valid(ci): ci.visible = false
			# Pre-solve all puzzles
			for i in GameState.ghosts.size():
				GameState.puzzle_solved[i] = true
			# Auto-assemble letter and answer deduction
			GameState.letter_pieces_found[0] = true
			GameState.letter_pieces_found[1] = true
			GameState.letter_assembled = true
			GameState.deduction_answered = true
			GameState.clara_denial = false
			for lp in _letter_pieces:
				if is_instance_valid(lp): lp.visible = false
			show_locked_hint("🕵️  Your investigator's eye sees through every deception.")
		1: # Witch — mood shown from start
			for i in GameState.ghosts.size():
				if GameState.ghost_mood[i] == "neutral":
					GameState.ghost_mood[i] = "sad"
			show_locked_hint("🧙  Your mystic sense reads every ghost's sorrow.")
		2: # Scribe — casebook pre-filled
			for i in GameState.ghosts.size():
				var g : Dictionary = GameState.ghosts[i]
				var entry : String = str(g["name"]) + " — " + str(g["journal_clue"])
				if not GameState.journal_entries.has(entry):
					GameState.journal_entries.append(entry)
			show_locked_hint("📖  Your casebook fills itself with notes.")
		3: # Wanderer
			show_locked_hint("🌿  Your wanderer's luck guides your hand.")
