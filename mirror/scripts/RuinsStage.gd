extends Node2D
## 机械废墟·第一阶段场景
## 5层视差背景 + 玩家苏醒点
## 剧情由玩家走近"记忆残影"NPC按E对话触发（NPC.gd 逻辑复用）

func _ready() -> void:
	_build_parallax()


## 构建5层视差背景（滚动速度从远到近递增）
func _build_parallax() -> void:
	var bg := ParallaxBackground.new()
	add_child(bg)
	# [文件名, motion_scale, z_index]
	var layers := [
		["l1_sky.png", 0.1, -5],
		["l2_far_ruins.png", 0.3, -4],
		["l3_mid_buildings.png", 0.6, -3],
		["l4_ground.png", 1.0, -2],
		["l5_foreground.png", 1.3, -1],
	]
	var dir := "res://art/backgrounds/ruins/"
	for entry in layers:
		var layer := ParallaxLayer.new()
		layer.motion_scale = Vector2(entry[1], 1.0)
		layer.motion_mirroring.x = 2560
		var sprite := Sprite2D.new()
		sprite.texture = load(dir + entry[0])
		sprite.centered = false
		sprite.z_index = entry[2]
		layer.add_child(sprite)
		bg.add_child(layer)
