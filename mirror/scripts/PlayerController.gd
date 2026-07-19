extends CharacterBody2D
## 玩家控制器 - 状态机驱动动画 + 物理叠加
## 支持: idle/walk/run/jump/fall/crouch/hurt
## 使用AnimationPlayer的cross-fade过渡确保无断层
## 斗篷/尾巴物理 + 耳朵/眼睛朝向 通过代码叠加在动画之上

# === 移动参数 ===
const MOVE_SPEED := 180.0
const RUN_SPEED := 320.0
const JUMP_VELOCITY := -520.0
const GRAVITY := 980.0
const CROUCH_SPEED := 60.0

# === 动画过渡时间 ===
const BLEND := {
	"idle": 0.15,
	"walk": 0.12,
	"run": 0.1,
	"jump_start": 0.04,
	"jump_loop": 0.08,
	"fall": 0.1,
	"land": 0.0,
	"crouch": 0.15,
	"hurt": 0.0,
}

# === 节点引用 ===
@onready var _anim: AnimationPlayer = $AnimationPlayer
@onready var _skeleton: Skeleton2D = $容器/Skeleton2D

# === 状态 ===
var _facing: int = 1  # 1=右, -1=左
var _current_state: StringName = &"idle"
var _is_crouching: bool = false
var _hurt_timer: float = 0.0

# === 物理叠加: 斗篷弹簧 ===
var _cape_bone_idx: int = -1
var _cape_rot: float = 0.0
var _cape_vel: float = 0.0
const CAPE_STIFFNESS := 8.0
const CAPE_DAMPING := 3.0
const CAPE_MAX_ROT := 0.8

# === 物理叠加: 尾巴弹簧 ===
var _tail_bone_idx: int = -1
var _tail_rot: float = 0.0
var _tail_vel: float = 0.0
const TAIL_STIFFNESS := 6.0
const TAIL_DAMPING := 2.5
const TAIL_MAX_ROT := 1.0

# === LookAt: 耳朵/眼睛朝向目标 (代码实现, 替代有det==0 bug的修改器) ===
# Skeleton2D 无 find_bone/get_bone_pose/set_bone_pose_rotation 等 Skeleton3D API
# 改用直接 Bone2D 节点引用 + 直接设置 rotation 属性
var _lookat_bones: Array[Bone2D] = []
var _lookat_targets: Array[Node2D] = []
var _lookat_rest_rots: Array[float] = []


func _ready() -> void:
	# 注意: Skeleton2D 无 find_bone() 方法, 斗篷/尾巴物理暂时禁用
	#_cape_bone_idx = _skeleton.find_bone("后斗篷")
	#_tail_bone_idx = _skeleton.find_bone("尾巴")
	# LookAt 由修改器栈版处理 (备份tscn已配置4个LookAt修改器), 不用代码版避免冲突
	# 运行时确保修改器栈启用 (编辑器内若disabled, 运行时启用)
	if _skeleton.modification_stack != null:
		_skeleton.modification_stack.enabled = true
	_anim.play("idle")


func _setup_lookat(bone_path: String, target_path: String) -> void:
	var bone: Bone2D = get_node_or_null(bone_path) as Bone2D
	if bone == null:
		push_warning("[LookAt] 找不到骨骼: " + bone_path)
		return
	var target: Node2D = get_node_or_null(target_path) as Node2D
	if target == null:
		push_warning("[LookAt] 找不到目标: " + target_path)
		return
	_lookat_bones.append(bone)
	_lookat_targets.append(target)
	_lookat_rest_rots.append(bone.rotation)


func _physics_process(delta: float) -> void:
	# === 1. 重力 ===
	if not is_on_floor():
		velocity.y += GRAVITY * delta

	# === 2. 水平移动 ===
	var input_x := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input_x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input_x += 1.0

	# 朝向
	if input_x != 0:
		var new_facing := 1 if input_x > 0 else -1
		if new_facing != _facing:
			_facing = new_facing
			scale.x = float(_facing)

	# 下蹲检测
	_is_crouching = Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	var speed := MOVE_SPEED
	if _is_crouching:
		speed = CROUCH_SPEED
	elif Input.is_physical_key_pressed(KEY_SHIFT):
		speed = RUN_SPEED
	velocity.x = input_x * speed

	# === 3. 跳跃 ===
	if Input.is_physical_key_pressed(KEY_SPACE) and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# === 4. 受击测试 (H键) ===
	if Input.is_physical_key_pressed(KEY_H) and _hurt_timer <= 0.0:
		_hurt_timer = 0.3

	# === 5. 应用物理 ===
	move_and_slide()

	# === 6. 状态机驱动动画 ===
	_update_state(delta)

	# === 7. 物理叠加 ===
	#_apply_cape_physics(delta)
	#_apply_tail_physics(delta)
	#_apply_lookat()  # 已恢复修改器栈版LookAt, 代码版禁用避免冲突


func _update_state(delta: float) -> void:
	# 简化状态机: 备份的tscn只有idle/walk两个动画
	# 其他状态(crouch/run/jump等)暂时回退到idle/walk, 待动画补齐后再启用
	var new_state: StringName = _current_state

	if abs(velocity.x) > 10.0:
		new_state = &"walk"
	else:
		new_state = &"idle"

	if new_state != _current_state:
		_current_state = new_state
		_play(String(new_state))


func _play(anim_name: String) -> void:
	if _anim.current_animation == anim_name:
		return
	var blend: float = BLEND.get(anim_name, 0.15)
	_anim.play(anim_name, blend)


# === 斗篷弹簧物理 ===
func _apply_cape_physics(delta: float) -> void:
	if _cape_bone_idx < 0:
		return
	var target_rot: float = 0.0
	if abs(velocity.x) > 10.0:
		target_rot = -clampf(velocity.x / 300.0, -1.0, 1.0) * CAPE_MAX_ROT * 0.5
	if not is_on_floor():
		if velocity.y < -50.0:
			target_rot += -0.4
		elif velocity.y > 50.0:
			target_rot += 0.6
	target_rot *= float(_facing)
	var force: float = (target_rot - _cape_rot) * CAPE_STIFFNESS
	_cape_vel += force * delta
	_cape_vel *= 1.0 - CAPE_DAMPING * delta
	_cape_rot += _cape_vel * delta
	_cape_rot = clampf(_cape_rot, -CAPE_MAX_ROT, CAPE_MAX_ROT)
	_skeleton.set_bone_pose_rotation(_cape_bone_idx, _cape_rot)


# === 尾巴弹簧物理 ===
func _apply_tail_physics(delta: float) -> void:
	if _tail_bone_idx < 0:
		return
	var target_rot: float = 0.0
	if abs(velocity.x) > 10.0:
		target_rot = clampf(velocity.x / 300.0, -1.0, 1.0) * TAIL_MAX_ROT * 0.4
	if not is_on_floor():
		if velocity.y > 50.0:
			target_rot += 0.5
		elif velocity.y < -50.0:
			target_rot -= 0.3
	target_rot *= float(_facing)
	var force: float = (target_rot - _tail_rot) * TAIL_STIFFNESS
	_tail_vel += force * delta
	_tail_vel *= 1.0 - TAIL_DAMPING * delta
	_tail_rot += _tail_vel * delta
	_tail_rot = clampf(_tail_rot, -TAIL_MAX_ROT, TAIL_MAX_ROT)
	_skeleton.set_bone_pose_rotation(_tail_bone_idx, _tail_rot)


# === LookAt: 耳朵/眼睛朝向目标 (代码实现, 替代有det==0 bug的修改器) ===
# 原理: 在父骨骼坐标系中计算骨骼到目标的方向角度, 设置骨骼rotation
# 坐标系: 父骨骼坐标系 (自动处理角色翻转 scale.x=-1)
#   - parent.to_local(target.global_position) 将目标位置转换到父骨骼坐标系
#   - bone.position 是骨骼在父骨骼坐标系中的位置
#   - bone.rotation 是骨骼相对父骨骼的旋转角度
# 安全: 当方向向量长度<0.01时保持rest旋转, 避免数值异常
func _apply_lookat() -> void:
	for i in range(_lookat_bones.size()):
		var bone: Variant = _lookat_bones[i]
		var target: Variant = _lookat_targets[i]
		if not is_instance_valid(bone) or not is_instance_valid(target):
			continue
		var rest_rot: float = float(_lookat_rest_rots[i])
		var parent: Variant = bone.get_parent()
		if not (parent is Node2D):
			continue
		# 在父骨骼坐标系中计算方向
		var target_in_parent: Vector2 = parent.to_local(target.global_position)
		var direction: Vector2 = target_in_parent - bone.position
		if direction.length_squared() < 0.01:
			bone.rotation = rest_rot
			continue
		bone.rotation = direction.angle()
