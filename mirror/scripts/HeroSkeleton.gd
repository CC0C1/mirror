extends Node2D
## 主角骨骼动画驱动器
## 引用HeroSkeleton.tscn中的具体节点, 用代码驱动旋转/位移
## 用户可在编辑器手动调整节点位置, 此脚本只驱动rotation和position偏移
class_name HeroSkeleton

enum State { IDLE, RUN, JUMP, FALL, ATTACK, HURT }

@onready var _root: Node2D = $"."
@onready var _hip: Node2D = $Hip
@onready var _torso: Sprite2D = $Hip/Torso
@onready var _neck: Node2D = $Hip/Neck
@onready var _head: Sprite2D = $Hip/Neck/Head
@onready var _eye: Sprite2D = $Hip/Neck/Eye
@onready var _shoulder_l: Node2D = $Hip/ShoulderL
@onready var _shoulder_r: Node2D = $Hip/ShoulderR
@onready var _arm_l: Sprite2D = $Hip/ShoulderL/ArmL
@onready var _arm_r: Sprite2D = $Hip/ShoulderR/ArmR
@onready var _hand_l_joint: Node2D = $Hip/ShoulderL/HandL_Joint
@onready var _hand_r_joint: Node2D = $Hip/ShoulderR/HandR_Joint
@onready var _hip_l: Node2D = $Hip/HipL
@onready var _hip_r: Node2D = $Hip/HipR
@onready var _leg_l: Sprite2D = $Hip/HipL/LegL
@onready var _leg_r: Sprite2D = $Hip/HipR/LegR
@onready var _cape_back: Sprite2D = $CapeBack
@onready var _tail: Sprite2D = $Hip/Tail

var _state: State = State.IDLE
var _time: float = 0.0
var _facing: int = 1  # 1=右, -1=左

# 记录各节点的初始位置(动画在此基础上偏移)
var _hip_base_y: float
var _neck_base_y: float
var _head_base_y: float
var _cape_back_base_y: float


func _ready() -> void:
	_hip_base_y = _hip.position.y
	_neck_base_y = _neck.position.y
	_head_base_y = _head.position.y
	_cape_back_base_y = _cape_back.position.y


func set_facing(dir: int) -> void:
	if dir == 0:
		return
	_facing = dir
	_root.scale.x = float(dir)


func play_idle() -> void:
	_state = State.IDLE


func play_run() -> void:
	_state = State.RUN


func play_jump() -> void:
	_state = State.JUMP


func play_fall() -> void:
	_state = State.FALL


func play_attack() -> void:
	_state = State.ATTACK
	_time = 0.0


func play_hurt() -> void:
	_state = State.HURT
	_time = 0.0


func _process(delta: float) -> void:
	_time += delta
	match _state:
		State.IDLE: _anim_idle()
		State.RUN: _anim_run()
		State.JUMP: _anim_jump()
		State.FALL: _anim_fall()
		State.ATTACK: _anim_attack(delta)
		State.HURT: _anim_hurt(delta)


# ===== 待机: 呼吸起伏, 披风飘动 =====
func _anim_idle() -> void:
	var t := _time * 2.0
	var breath := sin(t) * 1.5
	_hip.position.y = _hip_base_y + breath
	_neck.position.y = _neck_base_y - breath * 0.5
	# 头微微左右晃
	_head.rotation = sin(t * 0.7) * 0.03
	# 披风慢飘
	_cape_back.rotation = sin(t * 0.8) * 0.08
	# 尾巴轻摇
	_tail.rotation = 0.5 + sin(t * 1.2) * 0.15
	# 手臂自然下垂微动
	_arm_l.rotation = sin(t * 0.9) * 0.05
	_arm_r.rotation = -sin(t * 0.9) * 0.05


# ===== 跑动: 四肢交替摆动 + 弹跳 =====
func _anim_run() -> void:
	var t := _time * 14.0
	# 弹跳
	var bounce := absf(sin(t)) * -4.0
	_hip.position.y = _hip_base_y + bounce
	_neck.position.y = _neck_base_y - bounce * 0.3
	# 腿部交替(大腿摆动)
	_leg_l.rotation = sin(t) * 0.6
	_leg_r.rotation = sin(t + PI) * 0.6
	# 手臂反向摆动
	_arm_l.rotation = sin(t + PI) * 0.7 - 0.2
	_arm_r.rotation = sin(t) * 0.7 - 0.2
	# 身体前倾
	_torso.rotation = 0.08
	_head.rotation = -0.03
	# 披风后扬
	_cape_back.rotation = -0.3 + sin(t * 0.5) * 0.05
	# 尾巴后扬摆动
	_tail.rotation = -0.2 + sin(t) * 0.2


# ===== 跳跃: 四肢收起 =====
func _anim_jump() -> void:
	_leg_l.rotation = -0.4
	_leg_r.rotation = -0.4
	_arm_l.rotation = -1.2
	_arm_r.rotation = -1.2
	_torso.rotation = -0.05
	_cape_back.rotation = 0.3
	_tail.rotation = 0.8


# ===== 下落: 四肢张开 =====
func _anim_fall() -> void:
	var t := _time * 6.0
	_leg_l.rotation = 0.3 + sin(t) * 0.1
	_leg_r.rotation = -0.3 - sin(t) * 0.1
	_arm_l.rotation = -0.8 + sin(t) * 0.15
	_arm_r.rotation = 0.8 - sin(t) * 0.15
	_cape_back.rotation = 0.5 + sin(t * 2.0) * 0.1
	_tail.rotation = 0.6 + sin(t) * 0.2


# ===== 攻击: 右臂挥击(0.5s) =====
var _attack_time: float = 0.0
const ATTACK_DURATION := 0.5

func _anim_attack(delta: float) -> void:
	_attack_time += delta
	var p := clampf(_attack_time / ATTACK_DURATION, 0.0, 1.0)
	# 三段: 蓄力(0-0.3) 挥击(0.3-0.6) 收回(0.6-1.0)
	if p < 0.3:
		var k := p / 0.3
		_arm_r.rotation = lerp(0.0, -1.8, k)
		_torso.rotation = lerp(0.0, -0.15, k)
	elif p < 0.6:
		var k := (p - 0.3) / 0.3
		_arm_r.rotation = lerp(-1.8, 1.5, k)
		_torso.rotation = lerp(-0.15, 0.2, k)
	else:
		var k := (p - 0.6) / 0.4
		_arm_r.rotation = lerp(1.5, 0.0, k)
		_torso.rotation = lerp(0.2, 0.0, k)
	# 左手保持, 披风随挥动
	_arm_l.rotation = -0.3
	_cape_back.rotation = sin(p * PI) * 0.4
	if p >= 1.0:
		_state = State.IDLE


# ===== 受伤: 抖动(0.3s) =====
var _hurt_time: float = 0.0
const HURT_DURATION := 0.3

func _anim_hurt(delta: float) -> void:
	_hurt_time += delta
	var p := clampf(_hurt_time / HURT_DURATION, 0.0, 1.0)
	# 水平抖动
	_hip.position.x = sin(_hurt_time * 40.0) * 2.0 * (1.0 - p)
	# 后仰
	_torso.rotation = lerp(0.0, -0.25, 1.0 - p)
	_head.rotation = lerp(0.0, -0.2, 1.0 - p)
	_arm_l.rotation = -0.5
	_arm_r.rotation = 0.5
	if p >= 1.0:
		_hip.position.x = 0.0
		_state = State.IDLE
