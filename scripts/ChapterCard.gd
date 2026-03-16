extends CanvasLayer

signal card_done

@onready var bg: ColorRect = $Bg
@onready var chapter_lbl: Label = $VBox/ChapterLbl
@onready var title_lbl: Label = $VBox/TitleLbl
@onready var continue_lbl: Label = $VBox/ContinueLbl
@onready var vbox: VBoxContainer = $VBox

var _waiting := false
var _dismissing := false  # BUG FIX: guard against _dismiss firing twice

func _ready() -> void:
	add_to_group("chapter_card")
	visible = false

func show_card(chapter: int) -> void:
	var titles: Array[String] = ["Night the First", "Night the Second", "Night the Third"]
	var subs: Array[String] = [
		"The Poisoned Lord  ·  The Guilty Butler  ·  The Ward Who Knew",
		"The Fortune Teller  ·  The Academic  ·  The Grandmother",
		"The Influencer  ·  The Chef  ·  The Ghost Who Got Lost",
	]
	if chapter < 0 or chapter >= titles.size(): return
	_dismissing = false
	chapter_lbl.text  = titles[chapter]
	title_lbl.text    = subs[chapter]
	continue_lbl.text = "— press any key or click to begin —"
	vbox.modulate.a   = 0.0
	visible  = true
	_waiting = false
	var tw: Tween = create_tween()
	tw.tween_property(vbox, "modulate:a", 1.0, 1.0)
	await tw.finished
	_waiting = true

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _waiting: return
	if event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		_dismiss()
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		_dismiss()

func _dismiss() -> void:
	if _dismissing: return  # prevent double-dismiss
	_dismissing = true
	_waiting = false
	var tw: Tween = create_tween()
	tw.tween_property(vbox, "modulate:a", 0.0, 0.5)
	await tw.finished
	visible = false
	get_tree().call_group("player", "unlock")
	emit_signal("card_done")
