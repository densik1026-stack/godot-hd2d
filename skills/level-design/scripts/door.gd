extends Area3D
## 문/출입구/맵 가장자리 출구. Collision Mask 에 플레이어 레이어를 넣고, 플레이어는 그룹 "player".
## 같은 씬의 도착 마커(Marker3D, 그룹 "spawn")는 이 Area3D 밖 1.5m 이상, -Z 가 걸어 나오는 방향.

@export_file("*.tscn") var target_scene: String
@export var target_spawn := ""  ## 목적지 씬의 Marker3D 이름. 예: "from_town_south"


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and not SceneRouter.busy:
		SceneRouter.go(target_scene, target_spawn)
