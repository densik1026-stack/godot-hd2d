# Dialogue box with typewriter effect. Not from a video; written for this skill, not run-tested.
# Scene: PanelContainer (this script) > VBoxContainer > NameLabel (Label), TextLabel (Label, autowrap on)
#        > NextIcon (TextureRect or Label "▼", last child of the VBox, Size Flags Horizontal = Shrink End).
#        Mark NameLabel, TextLabel, NextIcon as "Access as Unique Name" (%).
extends PanelContainer

signal finished

@export var chars_per_second := 33.0  # expose in options: slow 20 / normal 33 / instant 0

@onready var name_label: Label = %NameLabel
@onready var text_label: Label = %TextLabel
@onready var next_icon: Control = %NextIcon

var _lines: Array = []   # [{ "name": "Villager", "text": "..." }, ...]
var _index := 0
var _tween: Tween
var _icon_tween: Tween
var _icon_base_y := 0.0

func _ready() -> void:
	_icon_base_y = next_icon.position.y
	hide()

func start(lines: Array) -> void:
	_lines = lines
	_index = 0
	show()
	_show_line()

func _show_line() -> void:
	var line: Dictionary = _lines[_index]
	name_label.text = line.get("name", "")
	name_label.visible = name_label.text != ""
	text_label.text = line["text"]
	text_label.visible_ratio = 0.0
	_set_icon(false)
	if _tween:
		_tween.kill()
	if chars_per_second <= 0.0:
		_on_typed()
		return
	_tween = create_tween()
	_tween.tween_property(text_label, "visible_ratio", 1.0, text_label.text.length() / chars_per_second)
	_tween.finished.connect(_on_typed)

func _on_typed() -> void:
	text_label.visible_ratio = 1.0
	_set_icon(true)

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_accept"):
		return
	get_viewport().set_input_as_handled()
	if text_label.visible_ratio < 1.0:
		# one press = one step: first reveal the whole line
		_tween.kill()
		_on_typed()
		return
	_index += 1
	if _index < _lines.size():
		_show_line()
	else:
		hide()
		finished.emit()

func _set_icon(on: bool) -> void:
	next_icon.visible = on
	if _icon_tween:
		_icon_tween.kill()
	next_icon.position.y = _icon_base_y
	if on:
		_icon_tween = create_tween().set_loops()
		_icon_tween.tween_property(next_icon, "position:y", _icon_base_y + 2.0, 0.3).set_trans(Tween.TRANS_SINE)
		_icon_tween.tween_property(next_icon, "position:y", _icon_base_y, 0.3).set_trans(Tween.TRANS_SINE)
