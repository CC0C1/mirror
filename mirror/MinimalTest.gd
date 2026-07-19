extends CharacterBody2D
## 最简测试脚本 - 只播放idle动画, 不做任何其他操作

@onready var _anim: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_anim.play("idle")
