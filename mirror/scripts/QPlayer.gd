extends CharacterBody2D
## Q版验证玩家 - 使用QSkeleton骨骼动画
## A/D移动, Space跳, J攻击, 1/2切换武器, T生成怪物

var _skeleton: QSkeleton
var _move_speed: float = 220.0
var _jump_vel: float = -420.0
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var _attack_cd: float = 0.0
var _hurt_timer: float = 0.0
var _prev_jump: bool = false
var _prev_attack: bool = false
var _prev_t: bool = false
var _prev_w1: bool = false
var _prev_w2: bool = false


func _ready() -> void:
	add_to_group("player")
	_skeleton = QSkeleton.new()
	add_child(_skeleton)
	# 碰撞体
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(28, 64)
	col.shape = shape
	col.position = Vector2(0, -32)
	add_child(col)
	# 攻击区域
	var atk := Area2D.new()
	atk.name = "AttackArea"
	atk.collision_layer = 1
	atk.collision_mask = 4
	var atk_col := CollisionShape2D.new()
	var atk_shape := RectangleShape2D.new()
	atk_shape.size = Vector2(70, 55)
	atk_col.shape = atk_shape
	atk_col.position = Vector2(38, -32)
	atk.add_child(atk_col)
	atk.monitoring = false
	add_child(atk)
	atk.body_entered.connect(_on_attack_hit)
	_skeleton.attack_hit.connect(func(): atk.monitoring = true; await get_tree().create_timer(0.12).timeout; atk.monitoring = false)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += _gravity * delta
	# 移动
	var dir: float = 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir += 1.0
	velocity.x = dir * _move_speed
	# 跳跃(边沿检测)
	var jump_pressed := Input.is_physical_key_pressed(KEY_SPACE)
	if jump_pressed and not _prev_jump and is_on_floor():
		velocity.y = _jump_vel
	_prev_jump = jump_pressed
	# 攻击(边沿检测)
	var attack_pressed := Input.is_physical_key_pressed(KEY_J)
	if attack_pressed and not _prev_attack and _attack_cd <= 0.0:
		_skeleton.play_attack()
		_attack_cd = 0.5
	_prev_attack = attack_pressed
	# 武器切换(边沿检测)
	var w1 := Input.is_physical_key_pressed(KEY_1)
	var w2 := Input.is_physical_key_pressed(KEY_2)
	if w1 and not _prev_w1:
		_skeleton.switch_weapon("sword_fish")
	if w2 and not _prev_w2:
		_skeleton.switch_weapon("staff_cane")
	_prev_w1 = w1
	_prev_w2 = w2
	# 生成怪物(边沿检测)
	var t_pressed := Input.is_physical_key_pressed(KEY_T)
	if t_pressed and not _prev_t:
		var scene := get_tree().current_scene
		if scene and scene.has_method("spawn_test_monster"):
			scene.spawn_test_monster()
	_prev_t = t_pressed

	_attack_cd -= delta
	move_and_slide()
	# 朝向
	if dir != 0.0:
		_skeleton.set_facing(int(sign(dir)))
	# 动画状态
	if _hurt_timer > 0.0:
		_hurt_timer -= delta
		_skeleton.play_hurt()
	elif not is_on_floor():
		if velocity.y < 0.0:
			_skeleton.play_jump()
		else:
			_skeleton.play_fall()
	elif absf(velocity.x) > 10.0:
		_skeleton.play_run()
	else:
		_skeleton.play_idle()


func take_damage(_amount: float) -> void:
	_hurt_timer = 0.3
	_skeleton.show_emote("hurt")


func _on_attack_hit(body: Node2D) -> void:
	if body.is_in_group("enemy"):
		body.take_damage(50.0)
		_skeleton.show_emote("happy")
