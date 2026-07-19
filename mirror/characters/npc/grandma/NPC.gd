extends Area2D
## NPC交互 - 多阶段对话，根据游戏进度触发不同对话
## npc_id 决定NPC类型，自动选择当前阶段的对话
## 动画通过 CharacterAnimator 统一管理

const CharacterAnimator = preload("res://scripts/components/CharacterAnimator.gd")

@export var npc_id: String = ""  # grandma / alan
@export var npc_name: String = "NPC"

var _triggered_this_approach: bool = false
var _player_in_range: bool = false
var _interaction_label: Label
var _body_rect: ColorRect
var _name_label: Label
var _prev_e: bool = false
var _animator: CharacterAnimator

# NPC 资源映射（PNG用于计算缩放，.tres用于帧动画）
const NPC_SPRITES: Dictionary = {
	"grandma": preload("res://characters/npc/grandma/spr_grandma.png"),
	"alan": preload("res://characters/companion/alan/spr_alan.png"),
}
const NPC_FRAMES: Dictionary = {
	"grandma": preload("res://characters/npc/grandma/spr_grandma.tres"),
	"alan": preload("res://characters/companion/alan/spr_alan.tres"),
}
const NPC_GRID_ROWS: Dictionary = {
	"grandma": 2,
	"alan": 4,
}


func _ready() -> void:
	_build_visual()
	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)


## 对话结束时回到 idle 动画
func _on_dialogue_ended() -> void:
	if _animator:
		_animator.play_custom("idle")


func _build_visual() -> void:
	var color: Color = Color(0.8, 0.7, 0.5)
	if npc_id == "alan":
		color = Color(0.9, 0.6, 0.7)
	_body_rect = get_node_or_null("Body")
	if _body_rect == null:
		_body_rect = ColorRect.new()
		_body_rect.offset_left = GameConstants.BODY_OFFSET_LEFT
		_body_rect.offset_top = GameConstants.BODY_OFFSET_TOP
		_body_rect.offset_right = GameConstants.BODY_OFFSET_RIGHT
		_body_rect.offset_bottom = GameConstants.BODY_OFFSET_BOTTOM
		_body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_body_rect)
	else:
		_body_rect.color = color
	# Body 设为透明，由精灵图接管显示
	_body_rect.color = Color(0, 0, 0, 0)
	# 创建动画组件
	_build_npc_animator()
	_name_label = Label.new()
	_name_label.text = npc_name
	_name_label.position = Vector2(-20, -50)
	_name_label.add_theme_font_size_override("font_size", 13)
	_name_label.add_theme_color_override("font_color", Color(0.9, 0.8, 0.6))
	add_child(_name_label)
	_interaction_label = Label.new()
	_interaction_label.text = "[E] 对话"
	_interaction_label.position = Vector2(-30, -70)
	_interaction_label.add_theme_font_size_override("font_size", 12)
	_interaction_label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.5))
	_interaction_label.visible = false
	add_child(_interaction_label)
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = GameConstants.CHAR_COLLIDER_SIZE
		col.shape = rect
		col.position = Vector2(0, GameConstants.COLLIDER_OFFSET_Y)
		add_child(col)
	collision_layer = GameConstants.LAYER_TRIGGER
	collision_mask = GameConstants.LAYER_CHARACTER_FULL
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## 创建NPC动画组件（通过 CharacterAnimator 统一管理）
func _build_npc_animator() -> void:
	var frames_res: SpriteFrames = NPC_FRAMES.get(npc_id, null)
	if frames_res == null:
		return
	_animator = CharacterAnimator.new()
	_animator.body_path = NodePath("Body")
	_animator.sprite_frames_res = frames_res
	_animator.sprite_texture = NPC_SPRITES.get(npc_id, null)
	_animator.default_faces_right = false
	_animator.grid_rows = NPC_GRID_ROWS.get(npc_id, 4)
	add_child(_animator)


func _process(_delta: float) -> void:
	if _player_in_range and not DialogueManager.is_active():
		if Input.is_physical_key_pressed(KEY_E) and not _prev_e:
			_trigger()
		_prev_e = Input.is_physical_key_pressed(KEY_E)


## 根据NPC类型和游戏进度返回当前对话ID
func _get_current_dialogue() -> String:
	if npc_id == "grandma":
		if not GameProgress.woke_up:
			return "wake_up"
		if GameProgress.died_once and not GameProgress.got_quest:
			return "get_quest"
		return "grandma_idle"
	if npc_id == "alan":
		if not GameProgress.alan_recruited:
			return "alan_join"
		return "alan_idle"
	return ""


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_player_in_range = true
		_interaction_label.visible = true
		var dlg := _get_current_dialogue()
		if dlg.ends_with("_idle"):
			_interaction_label.text = "[E] 交谈"
		else:
			_interaction_label.text = "[E] 对话"


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_player_in_range = false
		_interaction_label.visible = false


func _trigger() -> void:
	var dlg := _get_current_dialogue()
	if dlg == "":
		return
	_interaction_label.visible = false
	# 播放交谈动画
	if _animator:
		_animator.play_custom("talk")
	DialogueManager.start_dialogue(dlg)
