extends Node
## 오토로드 이름 `SceneRouter`. 문 -> 페이드 -> 씬 교체 -> 스폰 지점 배치.
## 새 씬의 루트(level.gd)가 _ready 에서 SceneRouter.place(player) 를 부른다.

const FADE := 0.25
const DOOR_COOLDOWN := 0.4  # 도착 직후 맞은편 문 Area3D가 다시 발동해 왕복하는 것을 막는다

var spawn_id := ""
var busy := false
var _rect: ColorRect


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_rect = ColorRect.new()
	_rect.color = Color.BLACK
	_rect.modulate.a = 0.0
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_rect)


func go(scene_path: String, to_spawn: String) -> void:
	if busy:  # body_entered 가 두 번 오는 경우가 있다
		return
	busy = true
	spawn_id = to_spawn
	await _fade(1.0)
	# 물리 콜백(body_entered) 안에서 씬을 바로 바꾸지 않는다
	get_tree().change_scene_to_file.call_deferred(scene_path)


## level.gd 의 _ready 에서 호출. 그룹 "spawn" 의 Marker3D 중 이름이 spawn_id 인 곳에 세운다.
func place(player: Node3D) -> void:
	var level := player.get_tree().current_scene
	var marker: Node3D = null
	for m in player.get_tree().get_nodes_in_group("spawn"):
		if m.name == spawn_id or (marker == null and spawn_id == ""):
			marker = m
	if marker:
		player.global_position = marker.global_position
		if player.has_method("face"):  # 마커의 -Z 가 걸어 나오는 방향
			player.face(-marker.global_transform.basis.z)
	elif spawn_id != "":
		push_error("스폰 지점 '%s' 가 %s 에 없다" % [spawn_id, level.scene_file_path if level else "?"])
	await _fade(0.0)
	await get_tree().create_timer(DOOR_COOLDOWN).timeout
	busy = false


func _fade(to: float) -> void:
	var t := create_tween()
	t.tween_property(_rect, "modulate:a", to, FADE)
	await t.finished
