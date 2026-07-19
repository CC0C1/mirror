extends Node2D
## Q版验证场景 - L型地图 + 跳台 + 密道 + 藏宝室 + 视差背景
## 按T生成怪物, 1/2切换武器

const QMonster = preload("res://scripts/QMonster.gd")

@onready var _player: CharacterBody2D = $Player
var _spawn_count: int = 0


func _ready() -> void:
	_build_parallax()


func _build_parallax() -> void:
	var bg := ParallaxBackground.new()
	add_child(bg)
	var layers := [
		["l1_sky.png", 0.1, -5],
		["l2_far_hills.png", 0.3, -4],
		["l3_mid_trees.png", 0.6, -3],
		["l4_ground.png", 1.0, -2],
		["l5_foreground.png", 1.3, -1],
	]
	var dir := "res://art/qtest/scenes/"
	for e in layers:
		var layer := ParallaxLayer.new()
		layer.motion_scale = Vector2(e[1], 1.0)
		layer.motion_mirroring.x = 2560
		var s := Sprite2D.new()
		s.texture = load(dir + e[0])
		s.centered = false
		s.z_index = e[2]
		layer.add_child(s)
		bg.add_child(layer)


## 按T生成怪物(场景控制器入口)
func spawn_test_monster() -> void:
	var kinds := [QMonster.Kind.SLIME, QMonster.Kind.BAT, QMonster.Kind.GHOST]
	var kind: QMonster.Kind = kinds[_spawn_count % 3]
	var m := CharacterBody2D.new()
	m.set_script(QMonster)
	m.kind = kind
	# 在玩家前方随机位置生成
	var px: float = _player.global_position.x
	m.global_position = Vector2(px + randf_range(200, 400), 350)
	add_child(m)
	_spawn_count += 1
	print("[测试] 生成怪物 #", _spawn_count, " 类型:", kind)
