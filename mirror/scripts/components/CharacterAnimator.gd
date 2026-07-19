extends Node2D
class_name CharacterAnimator
## 角色精灵帧动画组件（统一管理所有角色的动画）
## 通过 AnimatedSprite2D 播放 spritesheet 帧动画
## 支持两种模式：
##   1. sprite_frames_res = preload("...tres")  → 直接加载资源（推荐，可在编辑器管理帧）
##   2. sprite_texture = preload("...png")       → 代码自动切分（旧模式，兼容用）

# 动画播完信号（不循环动画播完后发射，外部可监听做状态切换）
signal anim_finished(anim_name: String)

# 动画状态
enum State { IDLE, RUN, JUMP, FALL, ATTACK, HURT, SKILL, DIE, CUSTOM }

@export var body_path: NodePath = "Body"
@export var sprite_frames_res: SpriteFrames  # .tres资源文件（优先使用）
@export var sprite_texture: Texture2D         # PNG精灵图（旧模式fallback）
@export var grid_cols: int = 4
@export var grid_rows: int = 4
@export var display_height: float = 48.0
## 精灵图默认朝向：true=朝右（默认），false=朝左
## 如果你的精灵图默认朝左，设为false即可修复方向反转bug
@export var default_faces_right: bool = true

var _body: CanvasItem
var _sprite: AnimatedSprite2D
var _frames: SpriteFrames
var _state: State = State.IDLE
var _facing: int = 1
var _hurt_overlay: ColorRect
var _hurt_tween: Tween


func _ready() -> void:
	_body = get_parent().get_node(body_path)
	if _body == null:
		push_error("[CharacterAnimator] 找不到Body节点: " + str(body_path))
		return
	if _body is ColorRect:
		(_body as ColorRect).color = Color(0, 0, 0, 0)
	# 优先使用 .tres 资源，否则用 PNG 代码切分
	if sprite_frames_res != null:
		_frames = sprite_frames_res
	elif sprite_texture != null:
		_build_sprite_frames()
	else:
		return  # 无纹理，跳过
	# 创建 AnimatedSprite2D
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = _frames
	# 计算缩放：让角色显示高度=display_height
	var tex: Texture2D = _get_source_texture()
	if tex != null:
		var frame_h: float = tex.get_height() / float(grid_rows)
		var scale_factor: float = display_height / frame_h
		_sprite.scale = Vector2(scale_factor, scale_factor)
	_sprite.position = Vector2(0, -display_height / 2.0)
	get_parent().add_child(_sprite)
	_sprite.play("idle")
	# 受击红色覆盖
	_hurt_overlay = ColorRect.new()
	_hurt_overlay.offset_left = -24.0
	_hurt_overlay.offset_top = -display_height
	_hurt_overlay.offset_right = 24.0
	_hurt_overlay.offset_bottom = 0.0
	_hurt_overlay.color = Color(1.0, 0.2, 0.2, 0.0)
	_hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_overlay.z_index = 1
	get_parent().add_child(_hurt_overlay)


func _process(_delta: float) -> void:
	if _sprite == null or _body == null:
		return
	_sprite.visible = _body.visible
	_sprite.modulate = _body.modulate


## 获取源纹理（用于计算缩放）
func _get_source_texture() -> Texture2D:
	if sprite_texture != null:
		return sprite_texture
	if sprite_frames_res != null and sprite_frames_res.get_frame_count("idle") > 0:
		var frame = sprite_frames_res.get_frame_texture("idle", 0)
		if frame is AtlasTexture:
			return (frame as AtlasTexture).atlas
		return frame
	return null


## 构建 SpriteFrames（旧模式，从 PNG 按网格切分）
func _build_sprite_frames() -> void:
	_frames = SpriteFrames.new()
	_frames.remove_animation("default")
	var fw: float = sprite_texture.get_width() / float(grid_cols)
	var fh: float = sprite_texture.get_height() / float(grid_rows)
	_add_anim("idle", 0, 4, 6.0, true, fw, fh)
	_add_anim("run", 1, 4, 12.0, true, fw, fh)
	_add_anim("attack", 2, 4, 15.0, false, fw, fh)
	_add_anim("die", 3, 4, 8.0, false, fw, fh)
	_add_single("jump", 0, 0, fw, fh)
	_add_single("fall", 0, 1, fw, fh)
	_add_single("hurt", 3, 0, fw, fh)
	_add_anim("skill", 2, 4, 12.0, false, fw, fh)


func _add_anim(name: String, row: int, count: int, fps: float, loop: bool, fw: float, fh: float) -> void:
	_frames.add_animation(name)
	_frames.set_animation_loop(name, loop)
	_frames.set_animation_speed(name, fps)
	for col in range(count):
		_frames.add_frame(name, _make_frame(row, col, fw, fh))


func _add_single(name: String, row: int, col: int, fw: float, fh: float) -> void:
	_frames.add_animation(name)
	_frames.set_animation_loop(name, false)
	_frames.set_animation_speed(name, 1.0)
	_frames.add_frame(name, _make_frame(row, col, fw, fh))


func _make_frame(row: int, col: int, fw: float, fh: float) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = sprite_texture
	atlas.region = Rect2(col * fw, row * fh, fw, fh)
	return atlas


## 设置朝向（修复方向反转bug）
func set_facing(dir: int) -> void:
	if dir == 0:
		return
	_facing = dir
	if _sprite:
		# 精灵图默认朝右时：向左(dir<0)翻转
		# 精灵图默认朝左时：向右(dir>0)翻转
		if default_faces_right:
			_sprite.flip_h = (dir < 0)
		else:
			_sprite.flip_h = (dir > 0)


func play_run() -> void:
	if _state == State.ATTACK or _state == State.HURT:
		return
	_set_state(State.RUN)
	_play("run")


func play_idle() -> void:
	if _state == State.ATTACK or _state == State.HURT:
		return
	_set_state(State.IDLE)
	_play("idle")


func play_jump() -> void:
	if _state == State.ATTACK:
		return
	_set_state(State.JUMP)
	_play("jump")


func play_fall() -> void:
	if _state == State.ATTACK:
		return
	_set_state(State.FALL)
	_play("fall")


func play_attack(_duration: float = 0.3) -> void:
	_set_state(State.ATTACK)
	_play("attack")


func play_hurt() -> void:
	_set_state(State.HURT)
	_play("hurt")
	_hurt_overlay.color.a = 0.5
	if _hurt_tween:
		_hurt_tween.kill()
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(_hurt_overlay, "color:a", 0.0, 0.3)


func play_skill() -> void:
	_set_state(State.SKILL)
	_play("skill")


func play_die() -> void:
	_set_state(State.DIE)
	_play("die")


## 播放自定义动画（Enemy的walk、NPC的talk等）
## auto_return: 不循环动画播完后是否自动回idle（false=只发射信号，由外部决定下一步）
func play_custom(anim_name: String, auto_return: bool = true) -> void:
	_set_state(State.CUSTOM)
	_play(anim_name, auto_return)


## 获取当前播放的动画名
func get_current_anim() -> String:
	if _sprite:
		return _sprite.animation
	return ""


## 设置精灵透明度（用于受击闪烁/死亡渐隐等）
func set_sprite_modulate(color: Color) -> void:
	if _sprite:
		_sprite.modulate = color


func _play(anim_name: String, auto_return: bool = true) -> void:
	if _sprite == null:
		return
	if not _sprite.sprite_frames.has_animation(anim_name):
		return
	if _sprite.animation_finished.is_connected(_on_anim_finished):
		_sprite.animation_finished.disconnect(_on_anim_finished)
	_sprite.play(anim_name)
	# 不循环动画播完后：自动回idle 或 仅发射信号
	if not _sprite.sprite_frames.get_animation_loop(anim_name):
		if auto_return:
			_sprite.animation_finished.connect(_on_anim_finished)
		else:
			_sprite.animation_finished.connect(_on_anim_no_return)


## 不自动回idle的回调（仅发射信号）
func _on_anim_no_return() -> void:
	if _sprite and _sprite.animation_finished.is_connected(_on_anim_no_return):
		_sprite.animation_finished.disconnect(_on_anim_no_return)
	anim_finished.emit(_sprite.animation if _sprite else "")


func _on_anim_finished() -> void:
	var finished_name: String = _sprite.animation if _sprite else ""
	anim_finished.emit(finished_name)
	if _state == State.DIE:
		return
	_set_state(State.IDLE)
	_play("idle")


func _set_state(s: State) -> void:
	_state = s


func get_state() -> State:
	return _state
