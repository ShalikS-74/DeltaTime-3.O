extends Node

var _sounds: Dictionary = {}
var _music: AudioStreamPlayer = null
var _bg_music: AudioStreamPlayer = null   # New: thunder/ambient background music
var _step_high: bool = false

func _ready() -> void:
	_load("solve",    "res://assets/sounds/solve.ogg")
	_load("click",    "res://assets/sounds/click.ogg")
	_load("wrong",    "res://assets/sounds/wrong.ogg")
	_load("select",   "res://assets/sounds/select.ogg")
	_load("open",     "res://assets/sounds/open.ogg")
	_load("hover",    "res://assets/sounds/hover.ogg")
	# step sound handled separately as looping walk layer (footstep_leaves.mp3)
	_load("clue",     "res://assets/sounds/clue.ogg")
	_load("rain",     "res://assets/sounds/rain.ogg")
	_load("thunder",  "res://assets/sounds/thunder.ogg")
	_load("lightning","res://assets/sounds/lightning.ogg")

	# ── Ambient chapter sting (one-shot atmospheric tone) ──────────────────
	var music_res: AudioStream = load("res://assets/sounds/chapter.ogg") as AudioStream
	if music_res:
		_music = AudioStreamPlayer.new()
		_music.stream = music_res
		_music.volume_db = -14.0
		_music.pitch_scale = 0.75   # slower = scarier
		_music.autoplay = false
		add_child(_music)

	# ── Background music: looping thunder/ambience track ──────────────────
	var bg_res: AudioStream = load("res://assets/sounds/bg_music.mp3") as AudioStream
	if bg_res:
		_bg_music = AudioStreamPlayer.new()
		_bg_music.stream = bg_res
		_bg_music.volume_db = -80.0   # start silent, fade in
		_bg_music.pitch_scale = 1.0
		_bg_music.autoplay = false
		add_child(_bg_music)
		# Loop: restart when track ends
		_bg_music.finished.connect(_on_bg_music_finished)
		# Start playing then fade in over 3 seconds
		_bg_music.play()
		_fade_bg_music_to(-18.0, 3.0)

	# ── Footstep leaves — looping walk layer ──────────────────────────────
	var walk_res: AudioStream = load("res://assets/sounds/footstep_leaves.mp3") as AudioStream
	if walk_res:
		_walk_music = AudioStreamPlayer.new()
		_walk_music.stream = walk_res
		_walk_music.volume_db = -80.0
		_walk_music.pitch_scale = 1.0
		_walk_music.autoplay = false
		add_child(_walk_music)
		_walk_music.finished.connect(_on_walk_finished)

func _on_walk_finished() -> void:
	if is_instance_valid(_walk_music) and _walk_music.playing:
		_walk_music.play()

# ── Walking footstep layer — loops while player moves ─────────────────────
var _walk_music: AudioStreamPlayer = null

func start_walk_sound() -> void:
	if not is_instance_valid(_walk_music): return
	if _walk_music.playing: return
	_walk_music.volume_db = -80.0
	_walk_music.play()
	var tw: Tween = create_tween()
	tw.tween_property(_walk_music, "volume_db", -14.0, 0.25).set_trans(Tween.TRANS_SINE)

func stop_walk_sound() -> void:
	if not is_instance_valid(_walk_music) or not _walk_music.playing: return
	var tw: Tween = create_tween()
	tw.tween_property(_walk_music, "volume_db", -80.0, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_walk_music.stop)

func _on_bg_music_finished() -> void:
	# Seamlessly loop the background music
	if is_instance_valid(_bg_music):
		_bg_music.play()

func _fade_bg_music_to(target_db: float, duration: float) -> void:
	if not is_instance_valid(_bg_music):
		return
	var tw: Tween = create_tween()
	tw.tween_property(_bg_music, "volume_db", target_db, duration).set_trans(Tween.TRANS_SINE)

func stop_bg_music(fade_duration: float = 2.0) -> void:
	if not is_instance_valid(_bg_music):
		return
	var tw: Tween = create_tween()
	tw.tween_property(_bg_music, "volume_db", -80.0, fade_duration).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_bg_music.stop)

func resume_bg_music(fade_duration: float = 1.5) -> void:
	if not is_instance_valid(_bg_music):
		return
	if not _bg_music.playing:
		_bg_music.volume_db = -80.0
		_bg_music.play()
	_fade_bg_music_to(-18.0, fade_duration)

func set_bg_music_volume(volume_db: float) -> void:
	if is_instance_valid(_bg_music):
		_bg_music.volume_db = volume_db

func _load(key: String, path: String) -> void:
	var res: AudioStream = load(path) as AudioStream
	if res:
		var p := AudioStreamPlayer.new()
		p.stream = res
		p.volume_db = -6.0
		add_child(p)
		_sounds[key] = p

func play(key: String) -> void:
	if key == "step":
		play_step()
		return
	if _sounds.has(key):
		(_sounds[key] as AudioStreamPlayer).play()

func play_step() -> void:
	if not _sounds.has("step"): return
	var p: AudioStreamPlayer = _sounds["step"] as AudioStreamPlayer
	_step_high = not _step_high
	p.pitch_scale = 1.6 if _step_high else 1.4
	p.volume_db = -4.0
	p.play()

func play_solve() -> void:
	if _sounds.has("solve"):
		var p: AudioStreamPlayer = _sounds["solve"] as AudioStreamPlayer
		p.pitch_scale = 1.5
		p.volume_db = -2.0
		p.play()

func play_wrong() -> void:
	if _sounds.has("wrong"):
		var p: AudioStreamPlayer = _sounds["wrong"] as AudioStreamPlayer
		p.pitch_scale = 0.7
		p.volume_db = -4.0
		p.play()

func play_select() -> void:
	if _sounds.has("select"):
		var p: AudioStreamPlayer = _sounds["select"] as AudioStreamPlayer
		p.pitch_scale = randf_range(1.2, 1.5)
		p.volume_db = -6.0
		p.play()

func play_open() -> void:
	if _sounds.has("open"):
		var p: AudioStreamPlayer = _sounds["open"] as AudioStreamPlayer
		p.pitch_scale = 0.9
		p.play()

func play_hover() -> void:
	if _sounds.has("hover"):
		var p: AudioStreamPlayer = _sounds["hover"] as AudioStreamPlayer
		p.volume_db = -12.0
		p.pitch_scale = 1.3
		p.play()

func play_click() -> void:
	play("click")

func play_typewriter_tick() -> void:
	if not _sounds.has("click"): return
	var p: AudioStreamPlayer = _sounds["click"] as AudioStreamPlayer
	# Don't interrupt if already playing — natural feel
	if p.playing: return
	p.volume_db = -22.0
	p.pitch_scale = randf_range(2.2, 2.8)
	p.play()

func start_rain() -> void:
	if not _sounds.has("rain"): return
	var p: AudioStreamPlayer = _sounds["rain"] as AudioStreamPlayer
	if p.playing: return
	p.volume_db = 6.0
	p.pitch_scale = 1.0
	var stream = p.stream
	if stream and stream.has_method("set_loop"):
		stream.set_loop(true)
	p.play()

func stop_rain() -> void:
	if _sounds.has("rain"):
		(_sounds["rain"] as AudioStreamPlayer).stop()

func play_thunder() -> void:
	if not _sounds.has("thunder"): return
	var p: AudioStreamPlayer = _sounds["thunder"] as AudioStreamPlayer
	p.volume_db = randf_range(-6.0, -2.0)
	p.pitch_scale = randf_range(0.85, 1.15)
	p.play()

func play_lightning_sound() -> void:
	if not _sounds.has("lightning"): return
	var p: AudioStreamPlayer = _sounds["lightning"] as AudioStreamPlayer
	p.volume_db = randf_range(-4.0, 0.0)
	p.pitch_scale = randf_range(0.9, 1.1)
	p.play()
