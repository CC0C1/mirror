extends CharacterBody2D
## Q版测试怪物 - 3种类型, 简单AI(追击/游荡)

enum Kind { SLIME, BAT, GHOST }

@export var kind: Kind = Kind.SLIME

var _sprite: Sprite2D
var _wing: Sprite2D
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var _move_speed: float = 80.0
var _hp: float = 100.0
var _t: float = 0.0
var _facing: int = 1

const MON_DIR := "res://art/qtest/monsters/"
const SHADER := preload("res://shaders/part_outline.gdshader")


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 4  # 怪物层, 被玩家攻击区(mask=4)检测
	collision_mask = 1   # 碰地面
	# 碰撞体
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(28, 32)
	col.shape = shape
	col.position = Vector2(0, -16)
	add_child(col)
	# 精灵
	var tex_name := "slime"
	var color := Color(0.6, 0.8, 0.9)
	match kind:
		Kind.SLIME:
			tex_name = "slime"
			color = Color(0.7, 0.9, 0.7)
		Kind.BAT:
			tex_name = "bat_body"
			color = Color(0.5, 0.4, 0.6)
		Kind.GHOST:
			tex_name = "ghost"
			color = Color(0.85, 0.85, 0.95)
	_sprite = Sprite2D.new()
	_sprite.texture = load(MON_DIR + tex_name + ".png")
	_sprite.position = Vector2(0, -20)
	_sprite.z_index = 1
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("outline_color", Color(0.1, 0.1, 0.15, 1.0))
	mat.set_shader_parameter("outline_width", 1.5)
	mat.set_shader_parameter("tint_color", color)
	_sprite.material = mat
	add_child(_sprite)
	# 蝙蝠加翅膀
	if kind == Kind.BAT:
		var wing := Sprite2D.new()
		wing.texture = load(MON_DIR + "bat_wing.png")
		wing.position = Vector2(-20, -20)
		wing.z_index = 0
		wing.modulate = color * 0.8
		var wmat := ShaderMaterial.new()
		wmat.shader = SHADER
		wmat.set_shader_parameter("outline_color", Color(0.1, 0.1, 0.15, 1.0))
		wmat.set_shader_parameter("outline_width", 1.2)
		wmat.set_shader_parameter("tint_color", color * 0.8)
		wing.material = wmat
		add_child(wing)
		_wing = wing
	_move_speed = 80.0 if kind == Kind.SLIME else 120.0


func _physics_process(delta: float) -> void:
	_t += delta
	# 重力(蝙蝠和幽灵不落)
	if kind == Kind.SLIME:
		if not is_on_floor():
			velocity.y += _gravity * delta
	# 追击玩家
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and _hp > 0.0:
		var dx: float = player.global_position.x - global_position.x
		_facing = int(sign(dx)) if absf(dx) > 5.0 else _facing
		if kind == Kind.BAT or kind == Kind.GHOST:
			# 飞行: 直接追
			var dy: float = player.global_position.y - global_position.y
			var dir := Vector2(dx, dy).normalized()
			velocity = dir * _move_speed
		else:
			# 地面: 水平追
			velocity.x = sign(dx) * _move_speed
		_sprite.flip_h = _facing < 0
	move_and_slide()
	# 弹跳动画
	match kind:
		Kind.SLIME:
			_sprite.scale.y = 1.0 + sin(_t * 8.0) * 0.1
			_sprite.scale.x = 1.0 - sin(_t * 8.0) * 0.05
		Kind.BAT:
			if _wing:
				_wing.scale.x = 1.0 + sin(_t * 20.0) * 0.3
		Kind.GHOST:
			_sprite.position.y = -20 + sin(_t * 3.0) * 5.0


func take_damage(amount: float) -> void:
	_hp -= amount
	_sprite.modulate = Color.RED
	await get_tree().create_timer(0.1).timeout
	_sprite.modulate = Color.WHITE
	if _hp <= 0.0:
		queue_free()
