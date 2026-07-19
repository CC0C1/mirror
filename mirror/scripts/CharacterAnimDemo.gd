extends Node2D
## 最小化角色动画验证 V2 - PNG部件 + 描边shader + 深度着色
## 用代码生成的机娘部件PNG替换色块，验证完整闭环
##
## 操作：A/D 移动，Space 跳跃，J 攻击

const PARTS_DIR := "res://art/characters/robot_girl/parts/"

# 部件配置：[文件名, 偏移x, 偏移y, 深度(0远1近)]
# pivot规则：每个Sprite的pivot在关节旋转中心
# 偏移是相对于父节点的关节位置

# 配色（代码着色，不依赖PNG颜色）
const COL_MAIN: Color = Color(0.72, 0.75, 0.80)      # 主色（机甲白）
const COL_FAR: Color = Color(0.45, 0.48, 0.52)       # 远侧部件（深）
const COL_NEAR: Color = Color(0.85, 0.87, 0.90)      # 近侧部件（浅）
const COL_HAIR: Color = Color(0.30, 0.22, 0.18)      # 头发
const COL_OUTLINE: Color = Color(0.06, 0.06, 0.09)   # 描边

# 部件节点
var _root: Node2D
var _torso: Sprite2D
var _head: Sprite2D
var _hair: Sprite2D
var _arm_upper_l: Node2D
var _arm_lower_l: Sprite2D
var _hand_l: Sprite2D
var _arm_upper_r: Node2D
var _arm_lower_r: Sprite2D
var _hand_r: Sprite2D
var _leg_upper_l: Node2D
var _leg_lower_l: Sprite2D
var _foot_l: Sprite2D
var _leg_upper_r: Node2D
var _leg_lower_r: Sprite2D
var _foot_r: Sprite2D
var _shadow: Sprite2D

# 描边shader
var _outline_shader: Shader

# 动画状态
enum State { IDLE, RUN, JUMP, FALL, ATTACK, HURT }
var _state: State = State.IDLE
var _anim_time: float = 0.0
var _state_time: float = 0.0
var _facing: int = 1
var _velocity_y: float = 0.0
var _pos_y: float = 400.0
var _is_grounded: bool = true
var _is_attacking: bool = false
const GRAVITY: float = 1200.0
const JUMP_FORCE: float = -520.0
const MOVE_SPEED: float = 220.0


func _ready() -> void:
	_outline_shader = Shader.new()
	_outline_shader.code = FileAccess.get_file_as_string("res://shaders/part_outline.gdshader")
	_build_character()
	_build_shadow()


func _make_part(texture_path: String, offset: Vector2, depth: float, parent: Node, color: Color = COL_MAIN) -> Sprite2D:
	"""创建部件精灵，带描边shader和深度着色"""
	var sprite := Sprite2D.new()
	sprite.texture = load(texture_path)
	sprite.centered = false
	sprite.offset = offset
	sprite.z_index = int(depth * 10)
	# 深度着色：越远越暗
	var shade: float = lerp(0.55, 1.0, depth)
	sprite.modulate = Color(color.r * shade, color.g * shade, color.b * shade)
	# 描边shader
	var mat := ShaderMaterial.new()
	mat.shader = _outline_shader
	mat.set_shader_parameter("outline_color", COL_OUTLINE)
	mat.set_shader_parameter("outline_width", 1.0)
	mat.set_shader_parameter("tint_color", sprite.modulate)
	sprite.material = mat
	parent.add_child(sprite)
	return sprite


func _make_joint(parent: Node, offset: Vector2) -> Node2D:
	"""创建关节节点（pivot容器）"""
	var joint := Node2D.new()
	joint.position = offset
	parent.add_child(joint)
	return joint


func _build_character() -> void:
	_root = Node2D.new()
	_root.position = Vector2(640, 400)
	add_child(_root)

	# 躯干（pivot在髋部）
	_torso = _make_part(PARTS_DIR + "torso.png", Vector2(-36, -120), 0.5, _root)

	# 头（pivot在颈部）
	_head = _make_part(PARTS_DIR + "head.png", Vector2(-24, -184), 0.55, _root)
	# 头发覆盖（用head图的上半部分，深色）
	_hair = _make_part(PARTS_DIR + "head.png", Vector2(-24, -184), 0.56, _root, COL_HAIR)
	_hair.region_rect = Rect2(0, 0, 48, 32)
	_hair.region_enabled = true

	# 左臂（远侧，深度低）
	_arm_upper_l = _make_joint(_root, Vector2(-30, -112))
	_make_part(PARTS_DIR + "arm_upper_l.png", Vector2(-14, 0), 0.35, _arm_upper_l)
	_arm_lower_l = _make_part(PARTS_DIR + "arm_lower_l.png", Vector2(-12, 60), 0.35, _arm_upper_l)
	_hand_l = _make_part(PARTS_DIR + "hand_l.png", Vector2(-11, 120), 0.3, _arm_upper_l)

	# 右臂（近侧，深度高）
	_arm_upper_r = _make_joint(_root, Vector2(30, -112))
	# 右臂用右侧镜像图
	var arm_ur := Sprite2D.new()
	arm_ur.texture = load(PARTS_DIR + "arm_upper_r.png")
	arm_ur.centered = false
	arm_ur.offset = Vector2(-14, 0)
	arm_ur.z_index = 7
	arm_ur.modulate = COL_NEAR
	var mat_ur := ShaderMaterial.new()
	mat_ur.shader = _outline_shader
	mat_ur.set_shader_parameter("outline_color", COL_OUTLINE)
	mat_ur.set_shader_parameter("outline_width", 1.0)
	mat_ur.set_shader_parameter("tint_color", COL_NEAR)
	arm_ur.material = mat_ur
	_arm_upper_r.add_child(arm_ur)
	_arm_lower_r = _make_part(PARTS_DIR + "arm_lower_r.png", Vector2(-12, 60), 0.75, _arm_upper_r)
	_hand_r = _make_part(PARTS_DIR + "hand_r.png", Vector2(-11, 120), 0.8, _arm_upper_r)

	# 左腿（远侧）
	_leg_upper_l = _make_joint(_root, Vector2(-14, 0))
	_make_part(PARTS_DIR + "leg_upper_l.png", Vector2(-16, 0), 0.35, _leg_upper_l)
	_leg_lower_l = _make_part(PARTS_DIR + "leg_lower_l.png", Vector2(-14, 80), 0.35, _leg_upper_l)
	_foot_l = _make_part(PARTS_DIR + "foot_l.png", Vector2(-16, 158), 0.3, _leg_upper_l)

	# 右腿（近侧）
	_leg_upper_r = _make_joint(_root, Vector2(14, 0))
	var leg_ur := Sprite2D.new()
	leg_ur.texture = load(PARTS_DIR + "leg_upper_r.png")
	leg_ur.centered = false
	leg_ur.offset = Vector2(-16, 0)
	leg_ur.z_index = 7
	leg_ur.modulate = COL_NEAR
	var mat_lr := ShaderMaterial.new()
	mat_lr.shader = _outline_shader
	mat_lr.set_shader_parameter("outline_color", COL_OUTLINE)
	mat_lr.set_shader_parameter("outline_width", 1.0)
	mat_lr.set_shader_parameter("tint_color", COL_NEAR)
	leg_ur.material = mat_lr
	_leg_upper_r.add_child(leg_ur)
	_leg_lower_r = _make_part(PARTS_DIR + "leg_lower_r.png", Vector2(-14, 80), 0.75, _leg_upper_r)
	_foot_r = _make_part(PARTS_DIR + "foot_r.png", Vector2(-16, 158), 0.8, _leg_upper_r)


func _build_shadow() -> void:
	# 用代码生成椭圆阴影纹理
	var img := Image.create(80, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 40
	var cy := 10
	for x in range(80):
		for y in range(20):
			var dx := (x - cx) / 40.0
			var dy := (y - cy) / 10.0
			var d := dx * dx + dy * dy
			if d < 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0.4 * (1.0 - d)))
	var tex := ImageTexture.create_from_image(img)
	_shadow = Sprite2D.new()
	_shadow.texture = tex
	_shadow.position = Vector2(0, 4)
	_shadow.z_index = -1
	_root.add_child(_shadow)


func _process(delta: float) -> void:
	_anim_time += delta
	_state_time += delta
	# 输入
	var dir: float = 0.0
	if Input.is_physical_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		dir += 1.0
	if dir != 0.0:
		_facing = int(sign(dir))
	_root.position.x += dir * MOVE_SPEED * delta
	# 跳跃
	if Input.is_physical_key_pressed(KEY_SPACE) and _is_grounded:
		_velocity_y = JUMP_FORCE
		_is_grounded = false
		_state = State.JUMP
		_state_time = 0.0
	# 攻击
	if Input.is_physical_key_pressed(KEY_J) and not _is_attacking and _is_grounded:
		_is_attacking = true
		_state = State.ATTACK
		_state_time = 0.0
	# 重力
	if not _is_grounded:
		_velocity_y += GRAVITY * delta
		_pos_y += _velocity_y * delta
		if _pos_y >= 400.0:
			_pos_y = 400.0
			_velocity_y = 0.0
			_is_grounded = true
			if _state == State.JUMP or _state == State.FALL:
				_state = State.IDLE
				_state_time = 0.0
		elif _velocity_y > 0 and _state == State.JUMP:
			_state = State.FALL
			_state_time = 0.0
	_root.position.y = _pos_y
	# 状态判定
	if _is_attacking:
		if _state_time > 0.4:
			_is_attacking = false
			_state = State.IDLE
			_state_time = 0.0
	elif _is_grounded:
		if absf(dir) > 0.1:
			_state = State.RUN
		else:
			if _state != State.IDLE:
				_state = State.IDLE
				_state_time = 0.0
	# 朝向
	_root.scale.x = _facing
	# 阴影
	var shadow_scale: float = 1.0 - clampf(absf(_pos_y - 400.0) / 200.0, 0.0, 0.5)
	_shadow.scale = Vector2(shadow_scale, shadow_scale)
	_shadow.modulate.a = shadow_scale
	# 动画
	match _state:
		State.IDLE: _anim_idle()
		State.RUN: _anim_run()
		State.JUMP: _anim_jump()
		State.FALL: _anim_fall()
		State.ATTACK: _anim_attack()


func _anim_idle() -> void:
	var breath: float = sin(_anim_time * 2.0) * 1.5
	_torso.position.y = breath
	_head.position.y = breath - 64
	_hair.position.y = breath - 64
	_arm_upper_l.rotation = deg_to_rad(8 + sin(_anim_time * 2.0) * 2)
	_arm_upper_r.rotation = deg_to_rad(-8 - sin(_anim_time * 2.0) * 2)
	_arm_lower_l.rotation = deg_to_rad(5)
	_arm_lower_r.rotation = deg_to_rad(-5)
	_leg_upper_l.rotation = deg_to_rad(2)
	_leg_upper_r.rotation = deg_to_rad(-2)
	_leg_lower_l.rotation = deg_to_rad(0)
	_leg_lower_r.rotation = deg_to_rad(0)
	_torso.rotation = 0


func _anim_run() -> void:
	var t: float = _anim_time * 12.0
	var bounce: float = absf(sin(t)) * -3.0
	_torso.position.y = bounce
	_head.position.y = bounce - 64
	_hair.position.y = bounce - 64
	_leg_upper_l.rotation = deg_to_rad(sin(t) * 35)
	_leg_upper_r.rotation = deg_to_rad(sin(t + PI) * 35)
	_leg_lower_l.rotation = deg_to_rad(maxf(0, -sin(t)) * 50)
	_leg_lower_r.rotation = deg_to_rad(maxf(0, -sin(t + PI)) * 50)
	_arm_upper_l.rotation = deg_to_rad(sin(t + PI) * 30 + 8)
	_arm_upper_r.rotation = deg_to_rad(sin(t) * 30 - 8)
	_arm_lower_l.rotation = deg_to_rad(20 + sin(t + PI) * 10)
	_arm_lower_r.rotation = deg_to_rad(20 + sin(t) * 10)
	_torso.rotation = deg_to_rad(-3)


func _anim_jump() -> void:
	_leg_upper_l.rotation = deg_to_rad(25)
	_leg_upper_r.rotation = deg_to_rad(-15)
	_leg_lower_l.rotation = deg_to_rad(60)
	_leg_lower_r.rotation = deg_to_rad(50)
	_arm_upper_l.rotation = deg_to_rad(-100)
	_arm_upper_r.rotation = deg_to_rad(-100)
	_arm_lower_l.rotation = deg_to_rad(-10)
	_arm_lower_r.rotation = deg_to_rad(-10)
	_torso.rotation = deg_to_rad(-5)


func _anim_fall() -> void:
	_leg_upper_l.rotation = deg_to_rad(-10)
	_leg_upper_r.rotation = deg_to_rad(5)
	_leg_lower_l.rotation = deg_to_rad(10)
	_leg_lower_r.rotation = deg_to_rad(20)
	_arm_upper_l.rotation = deg_to_rad(-45)
	_arm_upper_r.rotation = deg_to_rad(-45)
	_arm_lower_l.rotation = deg_to_rad(-30)
	_arm_lower_r.rotation = deg_to_rad(-30)
	_torso.rotation = deg_to_rad(0)


func _anim_attack() -> void:
	var p: float = _state_time / 0.4  # 0到1进度
	# 右臂挥击：后摆→前挥→收回
	if p < 0.3:
		# 蓄力后摆
		var t := p / 0.3
		_arm_upper_r.rotation = lerp(deg_to_rad(-8), deg_to_rad(-90), t)
		_arm_lower_r.rotation = lerp(deg_to_rad(-5), deg_to_rad(-60), t)
		_torso.rotation = lerp(0, deg_to_rad(-8), t)
	elif p < 0.6:
		# 前挥
		var t := (p - 0.3) / 0.3
		_arm_upper_r.rotation = lerp(deg_to_rad(-90), deg_to_rad(60), t)
		_arm_lower_r.rotation = lerp(deg_to_rad(-60), deg_to_rad(10), t)
		_torso.rotation = lerp(deg_to_rad(-8), deg_to_rad(8), t)
	else:
		# 收回
		var t := (p - 0.6) / 0.4
		_arm_upper_r.rotation = lerp(deg_to_rad(60), deg_to_rad(-8), t)
		_arm_lower_r.rotation = lerp(deg_to_rad(10), deg_to_rad(-5), t)
		_torso.rotation = lerp(deg_to_rad(8), 0, t)
	# 左臂和腿保持
	_arm_upper_l.rotation = deg_to_rad(15)
	_arm_lower_l.rotation = deg_to_rad(10)
	_leg_upper_l.rotation = deg_to_rad(-5)
	_leg_upper_r.rotation = deg_to_rad(5)
	_leg_lower_l.rotation = deg_to_rad(5)
	_leg_lower_r.rotation = deg_to_rad(5)
