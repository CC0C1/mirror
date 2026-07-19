extends Node2D
## 场景视差预览 - 移动鼠标/方向键查看5层视差滚动效果
## A/D 或 方向键 左右移动摄像机

var _cam: Camera2D
var _cam_x: float = 640.0
const MOVE_SPEED: float = 400.0


func _ready() -> void:
	_build_parallax()
	_cam = Camera2D.new()
	_cam.position = Vector2(640, 360)
	_cam.make_current()
	add_child(_cam)


func _build_parallax() -> void:
	var bg := ParallaxBackground.new()
	add_child(bg)
	# 5层配置: [文件名, motion_scale, z_index]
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
		layer.motion_mirroring.x = 2560  # 按图宽镜像循环
		var sprite := Sprite2D.new()
		sprite.texture = load(dir + entry[0])
		sprite.centered = false
		sprite.z_index = entry[2]
		layer.add_child(sprite)
		bg.add_child(layer)


func _process(delta: float) -> void:
	var dir: float = 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir += 1.0
	_cam_x += dir * MOVE_SPEED * delta
	_cam_x = clampf(_cam_x, 640, 2560 - 640)
	_cam.position.x = _cam_x
