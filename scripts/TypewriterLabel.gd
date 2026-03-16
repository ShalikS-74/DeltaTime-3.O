extends Label
class_name TypewriterLabel

signal typing_done

var _full_text: String = ""
var _char_index: int = 0
var _timer: float = 0.0
var _char_delay: float = 0.03
var _is_typing: bool = false
var _skip_requested: bool = false

func type_text(new_text: String, speed: float = 0.03) -> void:
	_full_text = new_text
	_char_index = 0
	_char_delay = speed
	_is_typing = true
	_skip_requested = false
	text = ""

func skip() -> void:
	if _is_typing:
		_skip_requested = true

func is_typing() -> bool:
	return _is_typing

func _process(delta: float) -> void:
	if not _is_typing:
		return
	if _skip_requested:
		text = _full_text
		_char_index = _full_text.length()
		_is_typing = false
		emit_signal("typing_done")
		return
	_timer += delta
	while _timer >= _char_delay and _char_index < _full_text.length():
		_timer -= _char_delay
		_char_index += 1
		text = _full_text.substr(0, _char_index)
		# Tick sound every 2 chars — not every single one (too fast/noisy)
		if _char_index % 2 == 0:
			AudioManager.play_typewriter_tick()
	if _char_index >= _full_text.length():
		_is_typing = false
		emit_signal("typing_done")
