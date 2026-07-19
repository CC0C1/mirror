extends CharacterBody2D
## AI伙伴 - 阿兰的跟随和战斗AI / 可被玩家操控
## is_controlled=true 时响应玩家输入，false 时执行跟随AI

const FOLLOW_DISTANCE: float = 80.0
const ATTACK_DISTANCE: float = 45.0
const ATTACK_COOLDOWN: float = 0.8
const ATTACK_DURATION: float = 0.25
const DASH_SPEED: float = 560.0
const DASH_DURATION: float = 0.15
const DASH_COOLDOWN_TIME: float = 0.6

var char_id: String = "alan"
var is_controlled: bool = false
var animator: CharacterAnimator

var _body_rect: ColorRect
var _name_label: Label
var _hp_bar: ProgressBar
var _control_indicator: ColorRect
var _attack_timer: float = 0.0
var _attack_rect: ColorRect
var _attack_shape: CollisionShape2D
var _facing: int = 1
var _stats: Dictionary = {}

# 跳跃/冲刺
var jumps_remaining: int = 0
var jump_velocity: float = GameConstants.JUMP_VELOCITY
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
# 倒下状态（HP归零后停止AI但保留重力）
var is_down: bool = false


func _ready() -> void:
	add_to_group("companions")
	_build_visual()
	_update_stats()
	# 动画组件
	animator = CharacterAnimator.new()
	animator.body_path = NodePath("BodyRect")
	animator.sprite_frames_res = preload("res://characters/companion/alan/spr_alan.tres")
	animator.sprite_texture = preload("res://characters/companion/alan/spr_alan.png")
	animator.default_faces_right = false
	add_child(animator)


func _build_visual() -> void:
	# 身体色块（粉色，区分主角绿色）
	_body_rect = ColorRect.new()
	_body_rect.name = "BodyRect"
	_body_rect.offset_left = GameConstants.BODY_OFFSET_LEFT
	_body_rect.offset_top = GameConstants.BODY_OFFSET_TOP
	_body_rect.offset_right = GameConstants.BODY_OFFSET_RIGHT
	_body_rect.offset_bottom = GameConstants.BODY_OFFSET_BOTTOM
	_body_rect.color = Color(0.9, 0.6, 0.7)
	_body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body_rect)
	# 名字标签
	_name_label = Label.new()
	_name_label.text = "阿兰"
	_name_label.position = Vector2(-20, -52)
	_name_label.add_theme_font_size_override("font_size", 12)
	_name_label.add_theme_color_override("font_color", Color(0.9, 0.7, 0.8))
	add_child(_name_label)
	# HP条
	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(-20, -42)
	_hp_bar.size = Vector2(40, 5)
	_hp_bar.max_value = 80
	_hp_bar.value = 80
	_hp_bar.show_percentage = false
	add_child(_hp_bar)
	# 操控高亮指示器（头顶箭头）
	_control_indicator = ColorRect.new()
	_control_indicator.position = Vector2(-6, -60)
	_control_indicator.size = Vector2(12, 6)
	_control_indicator.color = Color(0.4, 1.0, 0.4)
	_control_indicator.visible = false
	add_child(_control_indicator)
	# 攻击判定（默认禁用）
	var area := Area2D.new()
	area.collision_layer = GameConstants.LAYER_ATTACK_HITBOX
	area.collision_mask = GameConstants.LAYER_ATTACK_TARGET
	area.monitoring = false
	add_child(area)
	_attack_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = GameConstants.ATTACK_AREA_SIZE
	_attack_shape.shape = rect
	_attack_shape.position = Vector2(GameConstants.ATTACK_AREA_OFFSET_X, GameConstants.COLLIDER_OFFSET_Y)
	area.add_child(_attack_shape)
	_attack_rect = ColorRect.new()
	_attack_rect.position = Vector2(2, -32)
	_attack_rect.size = Vector2(36, 32)
	_attack_rect.color = Color(1, 0.8, 0.8, 0.3)
	_attack_rect.visible = false
	add_child(_attack_rect)
	# 碰撞形状
	var col := CollisionShape2D.new()
	var body_rect_shape := RectangleShape2D.new()
	body_rect_shape.size = GameConstants.CHAR_COLLIDER_SIZE
	col.shape = body_rect_shape
	col.position = Vector2(0, GameConstants.COLLIDER_OFFSET_Y)
	add_child(col)
	floor_snap_length = GameConstants.CHAR_FLOOR_SNAP
	collision_layer = GameConstants.LAYER_CHARACTER_FULL
	collision_mask = GameConstants.LAYER_CHARACTER_FULL


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	# 重力
	if not is_on_floor() and not is_dashing:
		velocity.y += gravity * delta
	if is_on_floor():
		jumps_remaining = 2
	# 倒下后只受重力不执行AI
	if is_down:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		move_and_slide()
		return
	_update_stats()
	if is_controlled:
		_process_player_input(delta)
	else:
		_process_ai(delta)
	move_and_slide()
	# 角色间碰撞分离（防止重叠卡死）
	_separate_from_others()
	# 更新动画
	_update_animation()
	# 计时器
	if _attack_timer > 0:
		_attack_timer -= delta
		_attack_rect.visible = _attack_timer > ATTACK_COOLDOWN - 0.15
	if is_dashing:
		dash_timer -= delta
		if dash_timer <= 0:
			is_dashing = false
	if dash_cooldown_timer > 0:
		dash_cooldown_timer -= delta


## 玩家操控输入
func _process_player_input(delta: float) -> void:
	# 跳跃
	if Input.is_action_just_pressed("jump") and jumps_remaining > 0 and not is_dashing:
		velocity.y = jump_velocity
		jumps_remaining -= 1
	# 冲刺
	if Input.is_action_just_pressed("dash") and dash_cooldown_timer <= 0 and not is_dashing:
		dash_timer = DASH_DURATION
		dash_cooldown_timer = DASH_COOLDOWN_TIME
		is_dashing = true
	# 移动
	if is_dashing:
		velocity.x = _facing * DASH_SPEED
		velocity.y = 0.0
	else:
		var dir := Input.get_axis("move_left", "move_right")
		if dir != 0.0:
			_facing = int(sign(dir))
			velocity.x = dir * _stats.get("movement_speed", 190.0)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	# 攻击
	if Input.is_action_just_pressed("attack") and _attack_timer <= 0 and GameManager.current_state == GameManager.State.BATTLE:
		_start_attack()


## AI跟随+战斗
func _process_ai(delta: float) -> void:
	var player := GameManager.player_node
	if player == null:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		return
	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	# 寻找最近敌人
	var nearest_enemy: Node2D = _find_nearest_enemy()
	if nearest_enemy:
		var to_enemy: Vector2 = nearest_enemy.global_position - global_position
		var enemy_dist: float = to_enemy.length()
		if enemy_dist <= ATTACK_DISTANCE:
			_try_attack(nearest_enemy, delta)
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		else:
			velocity = to_enemy.normalized() * _stats.get("movement_speed", 190.0) * 0.8
			_facing = int(sign(to_enemy.x)) if to_enemy.x != 0 else _facing
	elif dist > FOLLOW_DISTANCE:
		velocity = to_player.normalized() * _stats.get("movement_speed", 190.0) * 0.9
		_facing = int(sign(to_player.x)) if to_player.x != 0 else _facing
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	# 更新朝向
	if _body_rect and _facing != 0:
		_body_rect.scale.x = absf(_body_rect.scale.x) * _facing
	# AI辅助技能：玩家HP低于50%时回血
	_try_support_player(delta)


## AI辅助：玩家血量低时释放治疗
var _support_cooldown: float = 0.0
const SUPPORT_HEAL_COOLDOWN: float = 8.0  # 辅助治疗冷却8秒
const SUPPORT_HEAL_THRESHOLD: float = 0.5  # 玩家HP低于50%触发

func _try_support_player(delta: float) -> void:
	_support_cooldown = maxf(0.0, _support_cooldown - delta)
	if _support_cooldown > 0.0:
		return
	var player := GameManager.player_node
	if player == null or not is_instance_valid(player):
		return
	# 玩家HP低于阈值时回血
	if "current_hp" in player and "max_hp" in player:
		var hp_ratio: float = player.current_hp / maxf(1.0, player.max_hp)
		if hp_ratio < SUPPORT_HEAL_THRESHOLD:
			var heal_amount: float = 20.0
			player.heal(heal_amount)
			_support_cooldown = SUPPORT_HEAL_COOLDOWN
			# 辅助特效
			if animator:
				animator.play_skill()
			_spawn_heal_effect_on_player(player)


## 在玩家身上生成治疗特效（绿色光环）
func _spawn_heal_effect_on_player(player: Node2D) -> void:
	var ring := ColorRect.new()
	ring.offset_left = -25.0
	ring.offset_top = -40.0
	ring.offset_right = 25.0
	ring.offset_bottom = 20.0
	ring.color = Color(0.3, 1.0, 0.4, 0.6)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.8, 1.8), 0.5)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.5)
	tw.tween_callback(ring.queue_free)


## 更新动画状态
func _update_animation() -> void:
	if animator == null:
		return
	animator.set_facing(_facing)
	var s: int = animator.get_state()
	if s == CharacterAnimator.State.ATTACK or s == CharacterAnimator.State.HURT:
		return
	if not is_on_floor():
		if velocity.y < 0:
			animator.play_jump()
		else:
			animator.play_fall()
	else:
		if absf(velocity.x) > 10.0:
			animator.play_run()
		else:
			animator.play_idle()


## 开始攻击（玩家操控）
func _start_attack() -> void:
	_attack_timer = ATTACK_COOLDOWN
	_attack_rect.visible = true
	if animator:
		animator.play_attack()
	# 直接检测攻击范围内的敌人（不依赖Area2D monitoring）
	_deal_attack_damage()


## 尝试攻击（AI模式）
func _try_attack(enemy: Node2D, _delta: float) -> void:
	if _attack_timer > 0:
		return
	_attack_timer = ATTACK_COOLDOWN
	_attack_rect.visible = true
	if animator:
		animator.play_attack()
	var dir: float = signf(enemy.global_position.x - global_position.x)
	if dir == 0:
		dir = 1.0
	_facing = int(dir)
	_attack_shape.position.x = 20 * dir
	_attack_rect.position.x = 2 if dir > 0 else -38
	_deal_attack_damage()


## 实际造成伤害（扫描攻击范围内的敌人）
func _deal_attack_damage() -> void:
	var attack_range: float = 36.0
	var enemies := get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not enemy is Node2D:
			continue
		if not enemy.has_method("take_damage"):
			continue
		var d: float = global_position.distance_to(enemy.global_position)
		if d <= attack_range + 20.0:
			var dmg: float = _stats.get("attack_damage", 8.0)
			var crit_chance: float = _stats.get("crit_chance", 5.0)
			var is_crit: bool = randf() < crit_chance / 100.0
			if is_crit:
				dmg *= _stats.get("crit_damage", 150.0) / 100.0
			enemy.take_damage(dmg, is_crit)


## 寻找最近敌人
func _find_nearest_enemy() -> Node2D:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var nearest: Node2D = null
	var nearest_dist: float = 99999.0
	for enemy in enemies:
		if not enemy is Node2D:
			continue
		var d: float = global_position.distance_to(enemy.global_position)
		if d < nearest_dist and d < 200.0:
			nearest_dist = d
			nearest = enemy
	return nearest


## 更新属性
func _update_stats() -> void:
	_stats = CharacterManager.get_final_stats(char_id)
	var max_hp: float = _stats.get("max_hp", 80.0)
	_hp_bar.max_value = max_hp
	var runtime: Dictionary = CharacterManager.get_character(char_id)
	_hp_bar.value = runtime.get("current_hp", max_hp)


## 角色间碰撞分离（防止重叠卡死）
func _separate_from_others() -> void:
	# 与Player分离
	var player := GameManager.player_node
	if player and is_instance_valid(player) and player is CharacterBody2D:
		_separate_from(player)
	# 与其他Companion分离
	var companions := get_tree().get_nodes_in_group("companions")
	for comp in companions:
		if comp == self:
			continue
		if comp is CharacterBody2D and is_instance_valid(comp):
			_separate_from(comp)


func _separate_from(other: CharacterBody2D) -> void:
	var diff: Vector2 = global_position - other.global_position
	var dist: float = diff.length()
	var min_dist: float = GameConstants.CHAR_SEPARATE_DIST
	if dist < min_dist and dist > 0.01:
		var push: Vector2 = diff.normalized() * (min_dist - dist) * 0.5
		global_position += push
		other.global_position -= push
	elif dist <= 0.01:
		global_position += Vector2(14, 0)
		other.global_position -= Vector2(14, 0)


## 设置操控状态
func set_controlled(v: bool) -> void:
	is_controlled = v
	if _control_indicator:
		_control_indicator.visible = v
	_name_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4) if v else Color(0.9, 0.7, 0.8))


## 受击
func take_damage(amount: float, _is_crit: bool = false) -> void:
	var runtime: Dictionary = CharacterManager.get_character(char_id)
	if runtime.is_empty():
		return
	var max_hp: float = _stats.get("max_hp", 80.0)
	var dr: float = _stats.get("damage_reduction", 0.0)
	var actual: float = amount * (1.0 - dr / 100.0)
	runtime["current_hp"] = max(0.0, runtime.get("current_hp", max_hp) - actual)
	_hp_bar.value = runtime["current_hp"]
	if animator:
		animator.play_hurt()
	if runtime["current_hp"] <= 0:
		is_down = true
		_body_rect.modulate = Color(0.4, 0.4, 0.4)
		_name_label.text = "阿兰(倒下)"
