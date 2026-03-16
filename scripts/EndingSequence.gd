extends CanvasLayer

# Full emotional ending — each ghost's epitaph shown one by one, then final screen

func _ready() -> void:
	add_to_group("ending_sequence")
	visible = false

func play() -> void:
	visible = true
	get_tree().call_group("player", "lock")

	# Dark overlay
	var end_bg := ColorRect.new()
	end_bg.color = Color(0.0, 0.0, 0.0, 1.0)
	end_bg.size = Vector2(1152, 648)
	end_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(end_bg)

	var frak: FontFile = load("res://assets/fonts/UnifrakturMaguntia-Regular.ttf") as FontFile
	var elite: FontFile = load("res://assets/fonts/SpecialElite-Regular.ttf") as FontFile

	# Fade in from black
	end_bg.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(end_bg, "modulate:a", 1.0, 1.5)
	await tw.finished

	# Show each ghost's epitaph one by one
	var epitaph_lbl := Label.new()
	epitaph_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	epitaph_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	epitaph_lbl.size = Vector2(900, 100)
	epitaph_lbl.position = Vector2(126, 220)
	epitaph_lbl.add_theme_font_size_override("font_size", 18)
	epitaph_lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.70))
	epitaph_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if elite: epitaph_lbl.add_theme_font_override("font", elite)
	add_child(epitaph_lbl)

	var name_lbl := Label.new()
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.size = Vector2(900, 40)
	name_lbl.position = Vector2(126, 180)
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
	if elite: name_lbl.add_theme_font_override("font", elite)
	add_child(name_lbl)

	var glow_rect := ColorRect.new()
	glow_rect.size = Vector2(600, 2)
	glow_rect.position = Vector2(276, 215)
	glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow_rect)

	for i in GameState.ghosts.size():
		var g: Dictionary = GameState.ghosts[i]
		var col: Color = g["glow_color"] as Color
		var lum: float = (col.r + col.g + col.b) / 3.0
		glow_rect.color = Color(lum * 0.9, lum * 0.9, lum * 0.95, 0.5)
		name_lbl.text = g["emoji"] + "  " + g["name"]
		name_lbl.add_theme_color_override("font_color", Color(0.80, 0.80, 0.82, 0.9))
		epitaph_lbl.text = "\" " + g["answer"] + " \""
		epitaph_lbl.modulate.a = 0.0
		name_lbl.modulate.a = 0.0
		glow_rect.modulate.a = 0.0

		var tw2: Tween = create_tween().set_parallel(true)
		tw2.tween_property(epitaph_lbl, "modulate:a", 1.0, 0.7)
		tw2.tween_property(name_lbl, "modulate:a", 1.0, 0.7)
		tw2.tween_property(glow_rect, "modulate:a", 1.0, 0.7)
		await tw2.finished

		await get_tree().create_timer(1.1).timeout

		var tw3: Tween = create_tween().set_parallel(true)
		tw3.tween_property(epitaph_lbl, "modulate:a", 0.0, 0.4)
		tw3.tween_property(name_lbl, "modulate:a", 0.0, 0.4)
		tw3.tween_property(glow_rect, "modulate:a", 0.0, 0.4)
		await tw3.finished

		await get_tree().create_timer(0.2).timeout

	# Remove epitaph labels
	epitaph_lbl.queue_free()
	name_lbl.queue_free()
	glow_rect.queue_free()

	# Final screen
	var final_title := Label.new()
	final_title.text = "⚰  The Graveyard is Quiet  ⚰"
	final_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final_title.size = Vector2(1152, 80)
	final_title.position = Vector2(0, 160)
	final_title.add_theme_font_size_override("font_size", 36)
	final_title.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	final_title.modulate.a = 0.0
	if frak: final_title.add_theme_font_override("font", frak)
	add_child(final_title)

	var final_sub := Label.new()
	final_sub.text = "Nine souls. Nine truths. All at peace."
	final_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final_sub.size = Vector2(1152, 40)
	final_sub.position = Vector2(0, 255)
	final_sub.add_theme_font_size_override("font_size", 16)
	final_sub.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
	final_sub.modulate.a = 0.0
	if elite: final_sub.add_theme_font_override("font", elite)
	add_child(final_sub)

	var player_lbl := Label.new()
	player_lbl.text = "Laid to rest by  " + GameState.player_name
	player_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_lbl.size = Vector2(1152, 30)
	player_lbl.position = Vector2(0, 310)
	player_lbl.add_theme_font_size_override("font_size", 13)
	player_lbl.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45))
	player_lbl.modulate.a = 0.0
	if elite: player_lbl.add_theme_font_override("font", elite)
	add_child(player_lbl)

	var stars_lbl := Label.new()
	stars_lbl.text = "✦  ✦  ✦  ✦  ✦  ✦  ✦  ✦  ✦"
	stars_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars_lbl.size = Vector2(1152, 30)
	stars_lbl.position = Vector2(0, 360)
	stars_lbl.add_theme_font_size_override("font_size", 14)
	stars_lbl.add_theme_color_override("font_color", Color(0.60, 0.60, 0.60))
	stars_lbl.modulate.a = 0.0
	add_child(stars_lbl)

	var tw4: Tween = create_tween()
	tw4.tween_property(final_title, "modulate:a", 1.0, 2.0)
	await tw4.finished
	var tw5: Tween = create_tween().set_parallel(true)
	tw5.tween_property(final_sub, "modulate:a", 1.0, 1.5)
	tw5.tween_property(player_lbl, "modulate:a", 1.0, 1.5)
	await tw5.finished
	await get_tree().create_timer(0.5).timeout
	var tw6: Tween = create_tween()
	tw6.tween_property(stars_lbl, "modulate:a", 1.0, 1.5)
	await tw6.finished

	# ── Buttons — black/white gothic ─────────────────────────────────────────
	var sn : StyleBoxFlat = StyleBoxFlat.new()
	sn.bg_color = Color(0.06,0.06,0.06,0.95); sn.border_color = Color(0.85,0.85,0.85); sn.set_border_width_all(2)
	var sh : StyleBoxFlat = StyleBoxFlat.new()
	sh.bg_color = Color(0.18,0.18,0.18,0.98); sh.border_color = Color(1.00,1.00,1.00); sh.set_border_width_all(2)

	for bdata in [["← Give Up", 180, false], ["Try Again →", 740, true]]:
		var btn := Button.new()
		btn.text     = bdata[0]
		btn.size     = Vector2(220, 50)
		btn.position = Vector2(bdata[1], 430)
		btn.modulate.a = 0.0
		btn.add_theme_stylebox_override("normal",  sn.duplicate())
		btn.add_theme_stylebox_override("hover",   sh.duplicate())
		btn.add_theme_stylebox_override("pressed", sn.duplicate())
		btn.add_theme_color_override("font_color",       Color(0.85, 0.85, 0.85))
		btn.add_theme_color_override("font_hover_color", Color(1.00, 1.00, 1.00))
		btn.add_theme_font_size_override("font_size", 17)
		if frak: btn.add_theme_font_override("font", frak)
		var is_retry : bool = bdata[2]
		if is_retry:
			var saved_av : int    = GameState.player_avatar
			var saved_nm : String = GameState.player_name
			btn.pressed.connect(func():
				GameState.reset()
				GameState.player_avatar = saved_av
				GameState.player_name   = saved_nm
				GameState.skip_select   = true
				get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
			)
		else:
			btn.pressed.connect(func():
				GameState.reset()
				get_tree().change_scene_to_file("res://scenes/graveyard.tscn")
			)
		add_child(btn)
		var tw_b : Tween = create_tween()
		tw_b.tween_property(btn, "modulate:a", 1.0, 0.8)
		await tw_b.finished
