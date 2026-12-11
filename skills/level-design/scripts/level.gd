extends Node3D
## 맵 씬 루트. 구조:
##   Level(level.gd) / Geometry(GridMap·CSG) / Props / Spawns(Marker3D…) / Doors(door.gd…) / Player

@export var player: Node3D


func _ready() -> void:
	SceneRouter.place(player)
