extends Node2D
## 主角骨骼动画测试场景 - 按数字键切换动画状态
## 使用AnimationPlayer的cross-fade过渡, 确保切换无断层
## 过渡时间根据动作类型调整: 快速动作0.05s, 慢速动作0.2s

@onready var _anim: AnimationPlayer = $Hero/AnimationPlayer
@onready var _hero: CharacterBody2D = $Hero

var _facing: int = 1  # 1=右, -1=左

# 动画切换的过渡时间(秒)
# 受击/着地: 0s立即切换; 走跑跳: 0.15s平滑过渡
const TRANSITION := {
	"idle": 0.15,
	"walk": 0.15,
	"run": 0.1,
	"jump_start": 0.05,
	"jump_loop": 0.1,
	"fall": 0.1,
	"land": 0.0,
	"crouch": 0.15,
	"hurt": 0.0,
}


func _process(_delta: float) -> void:
	# 切换动画 (带过渡时间)
	if Input.is_physical_key_pressed(KEY_1):
		_play("idle")
	elif Input.is_physical_key_pressed(KEY_2):
		_play("walk")
	elif Input.is_physical_key_pressed(KEY_3):
		_play("run")
	elif Input.is_physical_key_pressed(KEY_4):
		_play("jump_start")
	elif Input.is_physical_key_pressed(KEY_5):
		_play("jump_loop")
	elif Input.is_physical_key_pressed(KEY_6):
		_play("fall")
	elif Input.is_physical_key_pressed(KEY_7):
		_play("land")
	elif Input.is_physical_key_pressed(KEY_8):
		_play("crouch")
	elif Input.is_physical_key_pressed(KEY_9):
		_play("hurt")
	# 翻转方向
	if Input.is_physical_key_pressed(KEY_A):
		_facing = -1
		_hero.scale.x = -1.0
	elif Input.is_physical_key_pressed(KEY_D):
		_facing = 1
		_hero.scale.x = 1.0


func _play(anim_name: String) -> void:
	if _anim.current_animation == anim_name:
		return
	var blend = TRANSITION.get(anim_name, 0.15)
	_anim.play(anim_name, blend)
