extends CharacterBody2D
## 玩家角色 - 横板移动、跳跃、近战攻击、受击

signal hp_changed(current: float, maximum: float)
signal attacked()
signal flask_changed(count: int)
signal flask_used()
signal skill_cast(slot: int)

# 从词场获取的属性
var stats: Dictionary = {}

# HP
var max_hp: float = 100.0
var current_hp: float = 100.0

# 攻击状态
var attack_cooldown: float = 0.0
var is_attacking: bool = false
var attack_timer: float = 0.0
const ATTACK_DURATION: float = 0.25
const ATTACK_COOLDOWN_TIME: float = 0.5

# 受击无敌状态
var invincible_timer: float = 0.0
const INVINCIBLE_DURATION: float = 0.8

# 顿帧（hit stop）：命中瞬间冻结时间增强打击感
var _hit_stop_end_time: float = 0.0

# 回血数字累计器
var _regen_accumulator: float = 0.0

# 重力（从项目设置获取）
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
# 跳跃力度
var jump_velocity: float = GameConstants.JUMP_VELOCITY

# 朝向：1=右, -1=左
var facing: int = 1

# 二段跳
var jumps_remaining: int = 0

# 冲刺
var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
const DASH_DURATION: float = 0.15
const DASH_SPEED: float = 560.0
const DASH_COOLDOWN_TIME: float = 0.6

# 药剂（POE风格，阈值自动触发）
var flask_count: int = 3
var flask_cooldown_timer: float = 0.0
const FLASK_THRESHOLD: float = 0.35
const FLASK_HEAL_RATIO: float = 0.5
const FLASK_COOLDOWN_TIME: float = 2.0

# 技能槽位（占位，效果待实现）
const SKILL_NAMES: Array[String] = ["技1", "技2", "技3", "技4"]
const SKILL_COOLDOWN_TIMES: Array[float] = [3.0, 5.0, 8.0, 12.0]
var skill_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]

# 是否被玩家操控（false时执行跟随AI）
var is_controlled: bool = true
# 操控高亮指示器
var _control_indicator: ColorRect
# 动画组件
var animator: CharacterAnimator
var _was_moving: bool = false
var _was_on_floor: bool = true
# 相机自动zoom（由DoorTrigger调用，不再基于x自动过渡）
var _camera: Camera2D
var _current_zoom: float = GameConstants.ZOOM_INDOOR

# 节点引用
@onready var attack_area: Area2D = $AttackArea
@onready var body_rect: ColorRect = $Body
@onready var attack_shape: CollisionShape2D = $AttackArea/CollisionShape2D


func _ready() -> void:
	GameManager.register_player(self)
	add_to_group("player")
	WordField.stats_recalculated.connect(_on_stats_recalculated)
	stats = WordField.get_stats()
	_apply_stats()
	# 连接攻击区域信号
	attack_area.body_entered.connect(_on_attack_area_body_entered)
	attack_area.monitoring = false
	# 操控高亮指示器（头顶箭头）
	_control_indicator = ColorRect.new()
	_control_indicator.position = Vector2(-6, -40)
	_control_indicator.size = Vector2(12, 6)
	_control_indicator.color = Color(0.4, 1.0, 0.4)
	add_child(_control_indicator)
	_update_control_indicator()
	# 动画组件
	animator = CharacterAnimator.new()
	animator.body_path = NodePath("Body")
	animator.sprite_frames_res = preload("res://characters/player/spr_player.tres")
	animator.sprite_texture = preload("res://characters/player/spr_player.png")
	animator.default_faces_right = false
	add_child(animator)
	# 相机引用（场景根下的Camera2D，非Player子节点）
	_camera = get_parent().get_node_or_null("Camera2D") as Camera2D


func _on_stats_recalculated(new_stats: Dictionary) -> void:
	var old_max := max_hp
	stats = new_stats
	_apply_stats()
	# HP 按比例调整
	if old_max > 0.0:
		var ratio := current_hp / old_max
		current_hp = minf(max_hp, max_hp * ratio)
	hp_changed.emit(current_hp, max_hp)


func _apply_stats() -> void:
	max_hp = stats.get("max_hp", 100.0)
	current_hp = minf(current_hp, max_hp)


func _physics_process(delta: float) -> void:
	# 重力（冲刺期间取消重力）
	if not is_on_floor() and not is_dashing:
		velocity.y += gravity * delta
	# 落地重置二段跳
	if is_on_floor():
		jumps_remaining = 2
	if is_controlled:
		_process_player_input(delta)
	else:
		_process_follow_ai(delta)
	move_and_slide()
	# 角色间碰撞分离（防止卡死：重叠时互相推开）
	_separate_from_companions()
	# 更新计时器
	_update_timers(delta)
	# 药剂自动触发（仅操控时）
	if is_controlled:
		_check_auto_flask()
	# HP 回复
	var regen: float = stats.get("hp_regen", 0.0)
	if regen > 0.0 and current_hp < max_hp:
		var healed := minf(max_hp - current_hp, regen * delta)
		current_hp += healed
		_regen_accumulator += healed
		if _regen_accumulator >= 1.0:
			_spawn_heal_number(_regen_accumulator)
			_regen_accumulator = 0.0
		hp_changed.emit(current_hp, max_hp)
	# 顿帧恢复检查
	_update_hit_stop()
	# 相机zoom平滑过渡到当前目标值
	_update_camera_zoom(delta)


## 设置目标zoom（由DoorTrigger调用）
func set_target_zoom(zoom_value: float) -> void:
	_current_zoom = zoom_value


## 平滑过渡相机zoom，并固定地面线屏幕位置（角色+地面线同时锚定）
func _update_camera_zoom(delta: float) -> void:
	if _camera == null:
		return
	# zoom 平滑过渡
	var target_vec := Vector2(_current_zoom, _current_zoom)
	_camera.zoom = _camera.zoom.lerp(target_vec, 3.0 * delta)
	# x 跟随玩家（手动lerp，避免smoothing干扰）
	var target_x: float = global_position.x
	_camera.global_position.x = lerp(_camera.global_position.x, target_x, 8.0 * delta)
	# y 固定在地面线（角色原点=脚底=地面线）
	_camera.global_position.y = GameConstants.GROUND_Y
	# offset让地面线在屏幕SCREEN_GROUND_RATIO处
	# 几何：screen_y = H/2 + (world_y - cam_y) * zoom - offset.y
	# 地面线(GROUND_Y=cam_y)落在 H*RATIO：H*RATIO = H/2 - offset.y
	# offset.y = H*(0.5-RATIO)  （offset是屏幕像素，与zoom无关）
	var screen_h: float = get_viewport_rect().size.y
	var target_offset_y: float = screen_h * (0.5 - GameConstants.SCREEN_GROUND_RATIO)
	_camera.offset.y = target_offset_y
	_camera.offset.x = 0.0


## 玩家操控时的输入处理
func _process_player_input(delta: float) -> void:
	# 跳跃（二段跳）
	if Input.is_action_just_pressed("jump") and jumps_remaining > 0 and not is_dashing:
		velocity.y = jump_velocity
		jumps_remaining -= 1
		if animator:
			animator.play_jump()
	# 冲刺触发
	if Input.is_action_just_pressed("dash") and dash_cooldown_timer <= 0.0 and not is_dashing:
		_start_dash()
	# 左右移动（冲刺期间由冲刺控制）
	if is_dashing:
		velocity.x = facing * DASH_SPEED
		velocity.y = 0.0
	else:
		var dir := Input.get_axis("move_left", "move_right")
		if dir != 0.0:
			facing = int(sign(dir))
			velocity.x = dir * stats.get("movement_speed", 200.0)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	# 攻击（仅战斗阶段）
	if Input.is_action_just_pressed("attack") and attack_cooldown <= 0.0 and GameManager.current_state == GameManager.State.BATTLE:
		_start_attack()
	# 技能（仅战斗阶段，占位）
	if GameManager.current_state == GameManager.State.BATTLE:
		for i in range(SKILL_NAMES.size()):
			if Input.is_action_just_pressed("skill_%d" % (i + 1)) and skill_cooldowns[i] <= 0.0:
				_cast_skill(i)
	# 更新动画状态
	_update_animation()


## 跟随AI（非操控时）
func _process_follow_ai(delta: float) -> void:
	# 跟随当前操控的角色（可能是阿兰）
	var target: Node2D = null
	var active_id: String = CharacterManager.get_active_id()
	if active_id == "player":
		target = null  # 自己是操控者，不应执行跟随AI
	else:
		target = CharacterManager.get_companion_node(active_id)
	if target == null or target == self:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		return
	var to_target: Vector2 = target.global_position - global_position
	var dist: float = to_target.length()
	if dist > 70.0:
		var dir: float = signf(to_target.x)
		if dir != 0.0:
			facing = int(dir)
			velocity.x = dir * stats.get("movement_speed", 200.0) * 0.85
		if to_target.y < -40.0 and is_on_floor():
			velocity.y = jump_velocity
			jumps_remaining -= 1
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)


## 更新操控高亮指示器
func _update_control_indicator() -> void:
	if _control_indicator:
		_control_indicator.visible = is_controlled


func _update_timers(delta: float) -> void:
	if attack_cooldown > 0.0:
		attack_cooldown -= delta
	if is_attacking:
		attack_timer -= delta
		if attack_timer <= 0.0:
			is_attacking = false
			attack_area.monitoring = false
	if invincible_timer > 0.0:
		invincible_timer -= delta
		# 闪烁效果
		body_rect.visible = fmod(invincible_timer, 0.15) < 0.075
	# 冲刺计时
	if is_dashing:
		dash_timer -= delta
		if dash_timer <= 0.0:
			is_dashing = false
			# 冲刺结束身体复位
			body_rect.scale = Vector2.ONE
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer -= delta
	# 药剂冷却
	if flask_cooldown_timer > 0.0:
		flask_cooldown_timer -= delta
	# 技能冷却递减
	for i in range(skill_cooldowns.size()):
		if skill_cooldowns[i] > 0.0:
			skill_cooldowns[i] -= delta
			if skill_cooldowns[i] < 0.0:
				skill_cooldowns[i] = 0.0


## 更新动画状态（每帧调用）
func _update_animation() -> void:
	if animator == null:
		return
	animator.set_facing(facing)
	# 攻击/受击中不覆盖
	var s: int = animator.get_state()
	if s == CharacterAnimator.State.ATTACK or s == CharacterAnimator.State.HURT or s == CharacterAnimator.State.SKILL:
		return
	# 空中
	if not is_on_floor():
		if velocity.y < 0:
			animator.play_jump()
		else:
			animator.play_fall()
	else:
		# 地面
		if absf(velocity.x) > 10.0:
			animator.play_run()
		else:
			animator.play_idle()


func _start_attack() -> void:
	is_attacking = true
	attack_timer = ATTACK_DURATION
	attack_cooldown = ATTACK_COOLDOWN_TIME / stats.get("attack_speed", 1.0)
	attack_area.monitoring = true
	# 攻击区域跟随朝向
	var shape_pos := attack_shape.position
	shape_pos.x = absf(shape_pos.x) * facing
	attack_shape.position = shape_pos
	# 攻击动画（由animator处理）
	animator.play_attack(ATTACK_DURATION)
	# 立即检查已重叠的敌人（body_entered不会对已在区域内的物体触发）
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("enemy"):
			_deal_damage_to_enemy(body)
	attacked.emit()


## 对敌人造成伤害
func _deal_damage_to_enemy(body: Node2D) -> void:
	var damage: float = stats.get("attack_damage", 20.0)
	# 暴击判定
	var is_crit := false
	var crit_chance: float = stats.get("crit_chance", 5.0) / 100.0
	if randf() < crit_chance:
		damage *= stats.get("crit_damage", 150.0) / 100.0
		is_crit = true
	body.take_damage(damage, is_crit)
	# 顿帧（暴击更长）
	_start_hit_stop(0.06 if is_crit else 0.035)
	# 暴击触发屏幕震动
	if is_crit:
		_screen_shake(4.0)
	# 在敌人位置生成伤害数字
	var enemy_pos: Vector2 = body.global_position
	_spawn_damage_number_at(damage, is_crit, enemy_pos)


## 玩家受击
func take_damage(amount: float) -> void:
	if invincible_timer > 0.0:
		return
	# 伤害减免
	var reduction: float = stats.get("damage_reduction", 0.0) / 100.0
	var actual_damage: float = amount * (1.0 - reduction)
	current_hp -= actual_damage
	hp_changed.emit(current_hp, max_hp)
	# 受击顿帧
	_start_hit_stop(0.03)
	# 生成伤害数字
	_spawn_damage_number(actual_damage, false)
	# 受击动画
	if animator:
		animator.play_hurt()
	if current_hp <= 0.0:
		current_hp = 0.0
		_handle_death()
	else:
		invincible_timer = INVINCIBLE_DURATION


## 处理死亡（P0阶段第一次死亡=复活剧情，后续死亡=返回安全点）
func _handle_death() -> void:
	if not GameProgress.died_once:
		# 第一次死亡：复活剧情
		_revive_at_cottage()
	else:
		# 后续死亡：返回村舍但不触发剧情
		_revive_at_cottage()


## 在记忆残影旁复活（废墟苏醒点）
func _revive_at_cottage() -> void:
	# 传送到废墟苏醒点
	global_position = Vector2(400, 500)
	# 恢复生命
	current_hp = max_hp
	hp_changed.emit(current_hp, max_hp)
	invincible_timer = 2.0  # 复活后短暂无敌
	# 复活后自动存档
	SaveManager.save_game()
	# 触发复活对话（仅第一次）
	if not GameProgress.died_once:
		await get_tree().create_timer(0.5).timeout
		DialogueManager.start_dialogue("revive")


## 攻击区域命中敌人（攻击期间有新敌人进入区域时触发）
func _on_attack_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemy"):
		_deal_damage_to_enemy(body)


func _spawn_damage_number(amount: float, is_crit: bool) -> void:
	_spawn_damage_number_at(amount, is_crit, global_position)


func _spawn_damage_number_at(amount: float, is_crit: bool, pos: Vector2) -> void:
	var dmg_label := Label.new()
	dmg_label.text = "%d!" % int(amount) if is_crit else str(int(amount))
	dmg_label.position = pos + Vector2(randf_range(-10, 10), -30)
	dmg_label.z_index = 100
	if is_crit:
		dmg_label.add_theme_font_size_override("font_size", 28)
		dmg_label.add_theme_color_override("font_color", Color.YELLOW)
	else:
		dmg_label.add_theme_font_size_override("font_size", 16)
		dmg_label.add_theme_color_override("font_color", Color.WHITE)
	# 挂到场景树
	get_tree().current_scene.add_child(dmg_label)
	# 浮动动画
	var tween := dmg_label.create_tween()
	tween.tween_property(dmg_label, "position:y", dmg_label.position.y - 40, 0.6)
	tween.parallel().tween_property(dmg_label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(dmg_label.queue_free)


## 治疗（由辅助技能调用）
func heal(amount: float) -> void:
	var healed: float = minf(max_hp - current_hp, amount)
	if healed <= 0.0:
		return
	current_hp += healed
	hp_changed.emit(current_hp, max_hp)
	_spawn_heal_number(healed)


## 生成回血数字（绿色，向上漂浮）
func _spawn_heal_number(amount: float) -> void:
	var label := Label.new()
	label.text = "+%d" % int(amount)
	label.position = global_position + Vector2(randf_range(-10, 10), -30)
	label.z_index = 100
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.3))
	get_tree().current_scene.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 40, 0.8)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.8)
	tween.tween_callback(label.queue_free)


## 角色间碰撞分离（防止重叠卡死）
func _separate_from_companions() -> void:
	var companions := get_tree().get_nodes_in_group("companions")
	for comp in companions:
		if not comp is CharacterBody2D or not is_instance_valid(comp):
			continue
		var diff: Vector2 = global_position - comp.global_position
		var dist: float = diff.length()
		var min_dist: float = GameConstants.CHAR_SEPARATE_DIST
		if dist < min_dist and dist > 0.01:
			var push: Vector2 = diff.normalized() * (min_dist - dist) * 0.5
			global_position += push
			comp.global_position -= push
		elif dist <= 0.01:
			# 完全重叠：随机方向推开
			global_position += Vector2(14, 0)
			comp.global_position -= Vector2(14, 0)


## 顿帧（hit stop）：命中瞬间冻结时间增强打击感
func _start_hit_stop(duration: float) -> void:
	_hit_stop_end_time = Time.get_ticks_msec() + duration * 1000.0
	Engine.time_scale = 0.05


## 顿帧恢复检查（用真实时间，不受time_scale影响）
func _update_hit_stop() -> void:
	if _hit_stop_end_time > 0.0 and Time.get_ticks_msec() >= _hit_stop_end_time:
		Engine.time_scale = 1.0
		_hit_stop_end_time = 0.0


## 屏幕震动（暴击时触发）
func _screen_shake(intensity: float) -> void:
	var scene := get_tree().current_scene
	scene.position = Vector2.ZERO
	var tween := scene.create_tween()
	tween.tween_property(scene, "position", Vector2(intensity, -intensity * 0.5), 0.04)
	tween.tween_property(scene, "position", Vector2(-intensity, intensity * 0.5), 0.04)
	tween.tween_property(scene, "position", Vector2(intensity * 0.5, -intensity * 0.3), 0.04)
	tween.tween_property(scene, "position", Vector2.ZERO, 0.04)


## 开始冲刺
func _start_dash() -> void:
	is_dashing = true
	dash_timer = DASH_DURATION
	dash_cooldown_timer = DASH_COOLDOWN_TIME
	# 冲刺期间无敌
	invincible_timer = DASH_DURATION
	# 冲刺动画：身体横向拉伸
	body_rect.scale = Vector2(1.6, 0.7)


## 药剂自动触发检查
func _check_auto_flask() -> void:
	if flask_count > 0 and flask_cooldown_timer <= 0.0 and max_hp > 0.0 and current_hp > 0.0:
		if current_hp / max_hp <= FLASK_THRESHOLD:
			_use_flask()


## 使用药剂
func _use_flask() -> void:
	flask_count -= 1
	flask_cooldown_timer = FLASK_COOLDOWN_TIME
	var heal_amount: float = max_hp * FLASK_HEAL_RATIO
	current_hp = minf(max_hp, current_hp + heal_amount)
	hp_changed.emit(current_hp, max_hp)
	flask_changed.emit(flask_count)
	flask_used.emit()
	_spawn_heal_number(heal_amount)
	_screen_shake(2.0)


## 拾取药剂
func add_flask(amount: int) -> void:
	flask_count += amount
	flask_changed.emit(flask_count)


## 拾取词碎片：随机加入一个未在词场的词；词场满则转化为药剂
func pickup_word_shard() -> void:
	var current_ids := WordField.get_word_ids()
	var all_words := WordSystem.get_all_words()
	var available: Array = []
	for word in all_words:
		if not current_ids.has(word["id"]):
			available.append(word["id"])
	if available.is_empty() or current_ids.size() >= 8:
		# 词场满，转化为药剂
		add_flask(1)
	else:
		var pick: String = available[randi() % available.size()]
		WordField.add_word(pick)


## 释放技能（占位：进入冷却并广播，效果待实现）
func _cast_skill(slot: int) -> void:
	skill_cooldowns[slot] = SKILL_COOLDOWN_TIMES[slot]
	skill_cast.emit(slot)


## 获取技能冷却比例（0=就绪, 1=刚释放），供UI显示
func get_skill_cooldown_ratio(slot: int) -> float:
	if slot < 0 or slot >= SKILL_COOLDOWN_TIMES.size():
		return 0.0
	var total: float = SKILL_COOLDOWN_TIMES[slot]
	if total <= 0.0:
		return 0.0
	return skill_cooldowns[slot] / total
