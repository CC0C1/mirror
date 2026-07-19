extends CharacterBody2D
## 小怪·狼人 - 追击AI、攻击、镜像玩家词场属性
## 动画通过 CharacterAnimator 统一管理

const Collectible = preload("res://scripts/Collectible.gd")
const CharacterAnimator = preload("res://scripts/components/CharacterAnimator.gd")

signal hp_changed(current: float, maximum: float)

# HP
var max_hp: float = 150.0
var current_hp: float = 150.0

# 属性（从玩家词场镜像）
var move_speed: float = 160.0
var attack_damage: float = 25.0
var attack_range: float = 45.0

# AI状态
var is_attacking: bool = false
var attack_cooldown: float = 1.0
const ATTACK_COOLDOWN_TIME: float = 1.5
const ATTACK_DURATION: float = 0.35
var attack_timer: float = 0.0
var facing: int = 1  # 1=右, -1=左

# 重力
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# 受击闪烁
var hit_flash_timer: float = 0.0

# 节点引用
@onready var attack_area: Area2D = $AttackArea
@onready var body_rect: ColorRect = $Body
@onready var attack_shape: CollisionShape2D = $AttackArea/CollisionShape2D

# 动画组件
var animator: CharacterAnimator
const SPRITE_TEX := preload("res://characters/enemy/wolf/spr_enemy.png")
const SPRITE_FRAMES := preload("res://characters/enemy/wolf/spr_enemy.tres")


func _ready() -> void:
	add_to_group("enemy")
	GameManager.register_enemy(self)
	_mirror_player_stats()
	WordField.stats_recalculated.connect(_on_stats_recalculated)
	attack_area.body_entered.connect(_on_attack_area_body_entered)
	attack_area.monitoring = false
	body_rect.color = Color(0, 0, 0, 0)
	# 创建动画组件
	animator = CharacterAnimator.new()
	animator.body_path = NodePath("Body")
	animator.sprite_frames_res = SPRITE_FRAMES
	animator.sprite_texture = SPRITE_TEX
	animator.default_faces_right = false
	animator.grid_rows = 4
	add_child(animator)
	# 监听动画完成（攻击/受击后回 idle/walk）
	animator.anim_finished.connect(_on_anim_finished)


## 镜像玩家属性（Boss = 玩家属性 × 1.5）
func _mirror_player_stats() -> void:
	var player_stats := WordField.get_stats()
	max_hp = player_stats.get("max_hp", 100.0) * 1.5
	current_hp = max_hp
	move_speed = player_stats.get("movement_speed", 200.0) * 0.8
	attack_damage = player_stats.get("attack_damage", 20.0) * 1.5


func _on_stats_recalculated(new_stats: Dictionary) -> void:
	var old_max := max_hp
	var old_ratio := current_hp / old_max if old_max > 0.0 else 1.0
	_mirror_player_stats()
	current_hp = max_hp * old_ratio
	hp_changed.emit(current_hp, max_hp)


func _physics_process(delta: float) -> void:
	# 配置阶段不行动
	if GameManager.current_state != GameManager.State.BATTLE:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	# 重力
	if not is_on_floor():
		velocity.y += gravity * delta
	# AI：追击玩家
	if GameManager.player_node and current_hp > 0.0:
		var to_player: Vector2 = GameManager.player_node.global_position - global_position
		var dist: float = absf(to_player.x)
		if dist > attack_range and not is_attacking:
			var dir: float = signf(to_player.x)
			if dir != 0.0:
				facing = int(dir)
			velocity.x = dir * move_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
			if attack_cooldown <= 0.0 and not is_attacking:
				_start_attack()
	else:
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
	move_and_slide()
	# 更新计时器
	if attack_cooldown > 0.0:
		attack_cooldown -= delta
	if is_attacking:
		attack_timer -= delta
		if attack_timer <= 0.0:
			is_attacking = false
			attack_area.monitoring = false
	# 动画状态机
	animator.set_facing(facing)
	if hit_flash_timer > 0.0:
		animator.set_sprite_modulate(Color.RED if fmod(hit_flash_timer, 0.1) < 0.05 else Color.WHITE)
		hit_flash_timer -= delta
	else:
		animator.set_sprite_modulate(Color.WHITE)
		if is_attacking:
			if animator.get_current_anim() != "attack":
				animator.play_custom("attack", false)
		else:
			_update_move_anim()


## 根据移动状态播放 idle/walk
func _update_move_anim() -> void:
	if absf(velocity.x) > 10.0:
		if animator.get_current_anim() != "walk":
			animator.play_custom("walk")
	else:
		if animator.get_current_anim() != "idle":
			animator.play_custom("idle")


## 动画播完回调（攻击/受击后回 idle/walk）
func _on_anim_finished(_anim_name: String) -> void:
	if current_hp <= 0.0:
		return
	_update_move_anim()


func _start_attack() -> void:
	is_attacking = true
	attack_timer = ATTACK_DURATION
	attack_cooldown = ATTACK_COOLDOWN_TIME
	attack_area.monitoring = true
	if GameManager.player_node:
		var dir: float = signf(GameManager.player_node.global_position.x - global_position.x)
		if dir != 0.0:
			facing = int(dir)
		var shape_pos := attack_shape.position
		shape_pos.x = absf(shape_pos.x) * dir
		attack_shape.position = shape_pos
	for body in attack_area.get_overlapping_bodies():
		if body == GameManager.player_node:
			body.take_damage(attack_damage)


func _on_attack_area_body_entered(body: Node2D) -> void:
	if body == GameManager.player_node:
		body.take_damage(attack_damage)


## 敌人受击
func take_damage(amount: float, is_crit: bool) -> void:
	current_hp -= amount
	hp_changed.emit(current_hp, max_hp)
	hit_flash_timer = 0.3
	if GameManager.player_node:
		var dir: float = signf(global_position.x - GameManager.player_node.global_position.x)
		if dir == 0.0:
			dir = 1.0
		velocity.x = dir * 180.0
	if randf() < 0.15:
		_spawn_collectible(Collectible.Type.WORD_SHARD)
	if current_hp <= 0.0:
		current_hp = 0.0
		QuestManager.progress_by_objective_id("kill_monster", 1)
		QuestManager.progress_by_objective_id("kill_elites", 1)
		_spawn_collectible(Collectible.Type.WORD_SHARD)
		if randf() < 0.3:
			_spawn_collectible(Collectible.Type.FLASK)
		if not GameProgress.killed_monster:
			GameProgress.on_monster_killed()
			_spawn_alan_npc()
		queue_free()


## 击杀怪物后在附近生成阿兰NPC
func _spawn_alan_npc() -> void:
	var NPC = load("res://characters/npc/grandma/NPC.gd")
	var alan_npc := Area2D.new()
	alan_npc.set_script(NPC)
	alan_npc.npc_id = "alan"
	alan_npc.npc_name = "阿兰"
	alan_npc.global_position = global_position + Vector2(-60, 0)
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(alan_npc)


## 在自身位置生成拾取物
func _spawn_collectible(t: int) -> void:
	var item := Collectible.new()
	item.position = global_position + Vector2(randf_range(-20, 20), -10)
	item.type = t
	get_tree().current_scene.add_child(item)
