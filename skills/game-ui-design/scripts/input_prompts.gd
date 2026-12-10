# Last-used input device tracker for button prompt icons (Godot 4.x). Written for this skill, NOT run-tested
# (no Godot on the authoring machine). API names checked against the Input / InputMap class reference.
# Setup: Project Settings -> Globals -> Autoload -> add this file as "InputPrompts".
# Usage:  InputPrompts.device_changed.connect(_refresh)   # device is one of the KIND_* strings
#         icon.texture = InputPrompts.icon_for("ui_accept")
# Icons:  put textures at  res://ui/prompts/<kind>/<key>.png  where <key> comes from key_for()
#         (e.g. keyboard/Z.png, xbox/0.png, playstation/0.png, nintendo/1.png). Change ICON_DIR to taste.
extends Node

signal device_changed(kind: String)

const KIND_KEYBOARD := "keyboard"
const KIND_XBOX := "xbox"            # also the fallback for unknown pads
const KIND_PLAYSTATION := "playstation"
const KIND_NINTENDO := "nintendo"
const ICON_DIR := "res://ui/prompts"
const STICK_THRESHOLD := 0.5         # ignore stick drift; a resting stick must not steal the prompt set

var kind := KIND_KEYBOARD
var pad_id := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep working in the pause menu
	assert(brand_of("PS5 Controller") == KIND_PLAYSTATION)
	assert(brand_of("Sony DualSense Wireless Controller") == KIND_PLAYSTATION)
	assert(brand_of("Nintendo Switch Pro Controller") == KIND_NINTENDO)
	assert(brand_of("Xbox Series Controller") == KIND_XBOX)
	assert(brand_of("Some Generic Gamepad") == KIND_XBOX)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

func _input(event: InputEvent) -> void:
	var new_kind := kind
	if event is InputEventKey or event is InputEventMouseButton:
		new_kind = KIND_KEYBOARD              # mouse MOTION is ignored on purpose: a bumped desk would flip icons
	elif event is InputEventJoypadButton:
		pad_id = event.device
		new_kind = brand_of(Input.get_joy_name(pad_id))
	elif event is InputEventJoypadMotion and absf(event.axis_value) > STICK_THRESHOLD:
		pad_id = event.device
		new_kind = brand_of(Input.get_joy_name(pad_id))
	if new_kind != kind:
		kind = new_kind
		device_changed.emit(kind)

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == pad_id and kind != KIND_KEYBOARD:
		kind = KIND_KEYBOARD
		device_changed.emit(kind)

## Pad brand from the SDL controller name. Unknown names fall back to Xbox glyphs (the PC default).
static func brand_of(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for word in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if n.contains(word):
			return KIND_PLAYSTATION
	for word in ["nintendo", "switch", "joy-con", "joycon"]:
		if n.contains(word):
			return KIND_NINTENDO
	return KIND_XBOX

## File key of the first binding of `action` that matches the current device, "" if none.
## Keyboard -> key name ("Z", "Escape"); pad -> JoyButton index ("0" is the BOTTOM face button on every brand).
func key_for(action: StringName) -> String:
	for ev in InputMap.action_get_events(action):
		if kind == KIND_KEYBOARD and ev is InputEventKey:
			var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
			return OS.get_keycode_string(code)
		if kind != KIND_KEYBOARD and ev is InputEventJoypadButton:
			return str(ev.button_index)
	return ""

func icon_for(action: StringName) -> Texture2D:
	var path := "%s/%s/%s.png" % [ICON_DIR, kind, key_for(action)]
	return load(path) if ResourceLoader.exists(path) else null
