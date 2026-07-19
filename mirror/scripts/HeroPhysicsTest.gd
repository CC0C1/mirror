extends CharacterBody2D
## 物理效果测试脚本 - A/D移动, Space跳跃, 让Jiggle修改器产生弹性跟随
## 此脚本只处理玩家输入移动角色, 骨骼物理效果由Skeleton2D+Jiggle节点产生

const MOVE_SPEED := 250.0
const JUMP_VELOCITY := -500.0
const GRAVITY := 980.0


func _physics_process(delta: float) -> void:
	# 重力
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	# 移动
	var dir := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir += 1.0
	velocity.x = dir * MOVE_SPEED
	# 跳跃
	if Input.is_physical_key_pressed(KEY_SPACE) and is_on_floor():
		velocity.y = JUMP_VELOCITY
	move_and_slide()
