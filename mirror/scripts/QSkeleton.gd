class_name QSkeleton
extends Node2D
## Q版骨骼动画系统 - 自动绑定14个部件, 代码驱动旋转
## 支持: idle/run/jump/fall/attack 五状态 + 朝向翻转 + 描边 + 深度着色 + 表情气泡
## 部件用白色剪影PNG, modulate着色, outline shader描边

enum State { IDLE, RUN, JUMP, FALL, ATTACK, HURT }

const PARTS_DIR := "res://art/qtest/char/parts/"
const WEAPONS_DIR := "res://art/qtest/weapons/"
const EMOTES_DIR := "res://art/qtest/emotes/"
const SHADER := preload("res://shaders/part_outline.gdshader")

signal attack_hit()  # 攻击命中帧(动画中段触发)

# 关节节点
var _root: Node2D
var _hip: Node2D
var _torso: Node2D
var _head: Node2D
var _arm_upper_l: Node2D
var _arm_lower_l: Node2D
var _hand_l: Node2D
var _arm_upper_r: Node2D
var _arm_lower_r: Node2D
var _hand_r: Node2D
var _leg_upper_l: Node2D
var _leg_lower_l: Node2D
var _foot_l: Node2D
var _leg_upper_r: Node2D
var _leg_lower_r: Node2D
var _foot_r: Node2D
var _weapon: Sprite2D
var _weapon_holder: Node2D  # 武器挂在右手

# 配色
var _skin := Color(1.0, 0.88, 0.75)
var _hair := Color(0.35, 0.25, 0.55)
var _cloth := Color(0.4, 0.55, 0.85)
var _armor := Color(0.7, 0.72, 0.78)
var _boot := Color(0.25, 0.2, 0.3)

var _state: State = State.IDLE
var _anim_time: float = 0.0
var _facing: int = 1  # 1=右, -1=左
var _attack_phase: float = 0.0
var _base_y: float = 0.0

# 表情气泡
var _emote: Sprite2D


func _ready() -> void:
	_build_skeleton()
	_set_facing(1)
	_play(State.IDLE)


## 构建骨骼层级: root -> hip -> torso -> head + arms + legs
func _build_skeleton() -> void:
	# 用Sprite2D做部件, Node2D做关节pivot
	# 层级: root(整体翻转) > hip(重心) > [torso > (head, arm_l, arm_r), leg_l, leg_r]
	_root = Node2D.new()
	add_child(_root)
	_base_y = 0.0

	_hip = _make_joint("hip", _root, Vector2(0, 0))

	# 躯干链
	_torso = _make_joint("torso", _hip, Vector2(0, -40))
	_make_part("torso", _torso, Vector2(-25, -50), 0, _cloth)
	# 肩部位置 = torso原点
	_head = _make_joint("head", _torso, Vector2(0, -50))
	_make_part("head", _head, Vector2(-30, -65), 0, _skin, _hair)

	# 右臂(前, z高)
	_arm_upper_r = _make_joint("arm_upper_r", _torso, Vector2(18, -42))
	_make_part("arm_upper_r", _arm_upper_r, Vector2(-11, -3), 0, _cloth)
	_arm_lower_r = _make_joint("arm_lower_r", _arm_upper_r, Vector2(0, 38))
	_make_part("arm_lower_r", _arm_lower_r, Vector2(-9, -2), 0, _skin)
	_hand_r = _make_joint("hand_r", _arm_lower_r, Vector2(0, 35))
	_make_part("hand_r", _hand_r, Vector2(-10, -10), 0, _skin)
	# 武器持有节点(挂在右手)
	_weapon_holder = Node2D.new()
	_weapon_holder.position = Vector2(0, 10)
	_hand_r.add_child(_weapon_holder)
	_weapon = _make_weapon("sword_fish")

	# 左臂(后, z低)
	_arm_upper_l = _make_joint("arm_upper_l", _torso, Vector2(-18, -42))
	_make_part("arm_upper_l", _arm_upper_l, Vector2(-11, -3), -1, _cloth)
	_arm_lower_l = _make_joint("arm_lower_l", _arm_upper_l, Vector2(0, 38))
	_make_part("arm_lower_l", _arm_lower_l, Vector2(-9, -2), -1, _skin)
	_hand_l = _make_joint("hand_l", _arm_lower_l, Vector2(0, 35))
	_make_part("hand_l", _hand_l, Vector2(-10, -10), -1, _skin)

	# 右腿(前)
	_leg_upper_r = _make_joint("leg_upper_r", _hip, Vector2(10, 0))
	_make_part("leg_upper_r", _leg_upper_r, Vector2(-12, -3), 0, _cloth)
	_leg_lower_r = _make_joint("leg_lower_r", _leg_upper_r, Vector2(0, 42))
	_make_part("leg_lower_r", _leg_lower_r, Vector2(-10, -2), 0, _armor)
	_foot_r = _make_joint("foot_r", _leg_lower_r, Vector2(0, 38))
	_make_part("foot_r", _foot_r, Vector2(-14, -6), 0, _boot)

	# 左腿(后)
	_leg_upper_l = _make_joint("leg_upper_l", _hip, Vector2(-10, 0))
	_make_part("leg_upper_l", _leg_upper_l, Vector2(-12, -3), -1, _cloth)
	_leg_lower_l = _make_joint("leg_lower_l", _leg_upper_l, Vector2(0, 42))
	_make_part("leg_lower_l", _leg_lower_l, Vector2(-10, -2), -1, _armor)
	_foot_l = _make_joint("foot_l", _leg_lower_l, Vector2(0, 38))
	_make_part("foot_l", _foot_l, Vector2(-14, -6), -1, _boot)

	# 表情气泡(头顶)
	_emote = Sprite2D.new()
	_emote.visible = false
	_emote.z_index = 100
	_emote.position = Vector2(0, -120)
	_emote.scale = Vector2(0.5, 0.5)
	_head.add_child(_emote)


func _make_joint(name: String, parent: Node2D, pos: Vector2) -> Node2D:
	var n := Node2D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n


func _make_part(tex_name: String, parent: Node2D, pos: Vector2, depth: int, color: Color, color2: Color = Color.TRANSPARENT) -> void:
	var s := Sprite2D.new()
	s.texture = load(PARTS_DIR + tex_name + ".png")
	s.position = pos
	s.z_index = depth
	# 深度着色: 远侧部件暗20%
	if depth < 0:
		color = color * 0.8
		if color2.a > 0:
			color2 = color2 * 0.8
	# 描边shader
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("outline_color", Color(0.1, 0.1, 0.15, 1.0))
	mat.set_shader_parameter("outline_width", 1.2)
	mat.set_shader_parameter("tint_color", color)
	s.material = mat
	parent.add_child(s)
	# 头部额外叠一层发型色
	if tex_name == "head" and color2.a > 0:
		var hair_s := Sprite2D.new()
		hair_s.texture = load(PARTS_DIR + "head.png")
		hair_s.position = pos
		hair_s.z_index = depth + 1
		var hmat := ShaderMaterial.new()
		hmat.shader = SHADER
		hmat.set_shader_parameter("outline_color", Color(0.1, 0.1, 0.15, 1.0))
		hmat.set_shader_parameter("outline_width", 1.2)
		hmat.set_shader_parameter("tint_color", color2)
		# 只显示头发区域: 用modulate的alpha做mask(简化: 直接叠加)
		hair_s.modulate = color2
		hair_s.material = hmat
		parent.add_child(hair_s)


func _make_weapon(weapon_name: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(WEAPONS_DIR + weapon_name + ".png")
	s.position = Vector2(15, 0)
	s.z_index = 5
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("outline_color", Color(0.1, 0.1, 0.15, 1.0))
	mat.set_shader_parameter("outline_width", 1.5)
	mat.set_shader_parameter("tint_color", Color(0.9, 0.85, 0.7))
	s.material = mat
	_weapon_holder.add_child(s)
	return s


## 切换武器
func switch_weapon(weapon_name: String) -> void:
	if _weapon:
		_weapon.texture = load(WEAPONS_DIR + weapon_name + ".png")


## 设置朝向
func _set_facing(dir: int) -> void:
	if dir == 0:
		return
	_facing = dir
	_root.scale.x = dir


## 播放状态
func _play(s: State) -> void:
	if _state == s:
		return
	_state = s
	_anim_time = 0.0
	if s == State.ATTACK:
		_attack_phase = 0.0


func play_idle() -> void: _play(State.IDLE)
func play_run() -> void: _play(State.RUN)
func play_jump() -> void: _play(State.JUMP)
func play_fall() -> void: _play(State.FALL)
func play_attack() -> void: _play(State.ATTACK)
func play_hurt() -> void: _play(State.HURT)


## 显示表情气泡
func show_emote(type: String) -> void:
	# type: "hurt"(哭), "rare"(流口水), "happy", "surprise"
	var color := Color.WHITE
	match type:
		"hurt": color = Color(0.6, 0.7, 1.0, 1.0)  # 蓝色泪滴
		"rare": color = Color(1.0, 0.8, 0.2, 1.0)   # 金色星星
		"happy": color = Color(1.0, 0.9, 0.3, 1.0)
		"surprise": color = Color(1.0, 0.5, 0.5, 1.0)
	_emote.texture = load(EMOTES_DIR + type + ".png")
	_emote.modulate = color
	_emote.visible = true
	# 1秒后隐藏
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(_emote, "visible", false, 0.0)


func set_facing(dir: int) -> void: _set_facing(dir)
func get_state() -> State: return _state


func _process(delta: float) -> void:
	_anim_time += delta
	match _state:
		State.IDLE: _anim_idle()
		State.RUN: _anim_run()
		State.JUMP: _anim_jump()
		State.FALL: _anim_fall()
		State.ATTACK: _anim_attack(delta)
		State.HURT: _anim_hurt()


# ===== 动画实现 =====
func _anim_idle() -> void:
	var t := _anim_time * 2.5
	var breath := sin(t) * 1.5
	_torso.position.y = -40 + breath
	_head.position.y = -50 + breath
	_head.rotation = sin(t * 0.7) * 0.03
	# 手臂自然下垂微摆
	_arm_upper_l.rotation = lerp(_arm_upper_l.rotation, 0.05, 0.1)
	_arm_upper_r.rotation = lerp(_arm_upper_r.rotation, -0.05, 0.1)
	_arm_lower_l.rotation = lerp(_arm_lower_l.rotation, 0.0, 0.1)
	_arm_lower_r.rotation = lerp(_arm_lower_r.rotation, 0.0, 0.1)
	# 腿伸直
	_leg_upper_l.rotation = lerp(_leg_upper_l.rotation, 0.0, 0.1)
	_leg_upper_r.rotation = lerp(_leg_upper_r.rotation, 0.0, 0.1)
	_leg_lower_l.rotation = lerp(_leg_lower_l.rotation, 0.0, 0.1)
	_leg_lower_r.rotation = lerp(_leg_lower_r.rotation, 0.0, 0.1)


func _anim_run() -> void:
	var t := _anim_time * 14.0
	var bounce := absf(sin(t)) * -3.0
	_hip.position.y = bounce
	_torso.position.y = -40 + bounce * 0.5
	_head.position.y = -50 + bounce * 0.5
	# 腿交替前后摆
	var leg_swing := 0.6
	_leg_upper_r.rotation = sin(t) * leg_swing
	_leg_upper_l.rotation = sin(t + PI) * leg_swing
	# 膝盖弯曲(腿向后时弯)
	_leg_lower_r.rotation = maxf(0.0, -sin(t)) * 0.8
	_leg_lower_l.rotation = maxf(0.0, -sin(t + PI)) * 0.8
	# 手臂反向摆
	var arm_swing := 0.5
	_arm_upper_r.rotation = sin(t + PI) * arm_swing - 0.1
	_arm_upper_l.rotation = sin(t) * arm_swing + 0.1
	_arm_lower_r.rotation = 0.3 + maxf(0.0, sin(t)) * 0.3
	_arm_lower_l.rotation = 0.3 + maxf(0.0, sin(t + PI)) * 0.3
	# 躯干微前倾
	_torso.rotation = lerp(_torso.rotation, 0.08, 0.2)


func _anim_jump() -> void:
	_torso.rotation = lerp(_torso.rotation, -0.05, 0.2)
	# 腿收起
	_leg_upper_r.rotation = lerp(_leg_upper_r.rotation, -0.4, 0.2)
	_leg_upper_l.rotation = lerp(_leg_upper_l.rotation, -0.3, 0.2)
	_leg_lower_r.rotation = lerp(_leg_lower_r.rotation, 0.9, 0.2)
	_leg_lower_l.rotation = lerp(_leg_lower_l.rotation, 0.7, 0.2)
	# 手臂上抬
	_arm_upper_r.rotation = lerp(_arm_upper_r.rotation, -1.2, 0.2)
	_arm_upper_l.rotation = lerp(_arm_upper_l.rotation, -1.0, 0.2)
	_arm_lower_r.rotation = lerp(_arm_lower_r.rotation, 0.3, 0.2)
	_arm_lower_l.rotation = lerp(_arm_lower_l.rotation, 0.3, 0.2)


func _anim_fall() -> void:
	_torso.rotation = lerp(_torso.rotation, 0.1, 0.15)
	# 腿伸开准备落地
	_leg_upper_r.rotation = lerp(_leg_upper_r.rotation, 0.2, 0.15)
	_leg_upper_l.rotation = lerp(_leg_upper_l.rotation, -0.1, 0.15)
	_leg_lower_r.rotation = lerp(_leg_lower_r.rotation, 0.2, 0.15)
	_leg_lower_l.rotation = lerp(_leg_lower_l.rotation, 0.3, 0.15)
	# 手臂张开
	_arm_upper_r.rotation = lerp(_arm_upper_r.rotation, 0.8, 0.15)
	_arm_upper_l.rotation = lerp(_arm_upper_l.rotation, -0.8, 0.15)
	_arm_lower_r.rotation = lerp(_arm_lower_r.rotation, 0.2, 0.15)
	_arm_lower_l.rotation = lerp(_arm_lower_l.rotation, 0.2, 0.15)


func _anim_attack(delta: float) -> void:
	_attack_phase += delta / 0.35  # 0.35秒攻击周期
	if _attack_phase >= 1.0:
		_play(State.IDLE)
		return
	# 三阶段: 蓄力(0-0.3) -> 挥击(0.3-0.6) -> 收招(0.6-1.0)
	var p := _attack_phase
	if p < 0.3:
		# 蓄力: 手臂后拉
		var k := p / 0.3
		_arm_upper_r.rotation = lerp(0.0, -1.5, k)
		_arm_lower_r.rotation = lerp(0.0, 0.8, k)
		_torso.rotation = lerp(0.0, -0.15, k)
	elif p < 0.6:
		# 挥击: 快速前挥
		var k := (p - 0.3) / 0.3
		_arm_upper_r.rotation = lerp(-1.5, 1.2, k)
		_arm_lower_r.rotation = lerp(0.8, 0.0, k)
		_torso.rotation = lerp(-0.15, 0.15, k)
		if k > 0.5 and not _attack_triggered:
			attack_hit.emit()
			_attack_triggered = true
	else:
		# 收招: 回归
		var k := (p - 0.6) / 0.4
		_arm_upper_r.rotation = lerp(1.2, 0.0, k)
		_arm_lower_r.rotation = lerp(0.0, 0.0, k)
		_torso.rotation = lerp(0.15, 0.0, k)
		_attack_triggered = false

var _attack_triggered: bool = false


func _anim_hurt() -> void:
	var t := _anim_time * 20.0
	var shake := sin(t) * 0.05
	_torso.rotation = shake
	_torso.position.y = -40 + sin(t * 2) * 2.0
	# 后仰
	_arm_upper_r.rotation = 0.5
	_arm_upper_l.rotation = -0.5
	_head.rotation = 0.1
