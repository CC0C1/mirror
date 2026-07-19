extends Node2D
## Village场景控制器 - 初始化室内外状态

const TILESET_TEX := preload("res://art/tilesets/tileset_ground.png")
const TILESET_RES := preload("res://art/tilesets/tileset_ground.tres")
const TILE_SIZE: int = 32

@onready var _outdoor_group: Node2D = $OutdoorGroup
@onready var _indoor_group: Node2D = $IndoorGroup


func _ready() -> void:
	# 运行时初始化：室内可见，室外隐藏
	if _indoor_group and is_instance_valid(_indoor_group):
		_indoor_group.modulate.a = 1.0
		_indoor_group.visible = true
	if _outdoor_group and is_instance_valid(_outdoor_group):
		_outdoor_group.modulate.a = 0.0
		_outdoor_group.visible = false
