extends CanvasLayer
## 对话UI - Galgame风格（立绘占位+打字机+选项分支+快捷键）
## 使用 ALWAYS process_mode，对话期间场景暂停但UI仍可响应

# 打字机速度（字/秒）
const TYPE_SPEED: float = 30.0
# 快捷键映射
const KEY_ADVANCE: Array = [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]

# 说话者头像映射（名字 -> 图片路径）
const PORTRAITS: Dictionary = {
	"阿嬷": "res://art/characters/char_grandma.jpg",
	"阿兰": "res://art/characters/char_alan.jpg",
	"主角": "res://art/characters/char_player.jpg",
	"内心": "res://art/characters/char_player.jpg",
}

var _portrait_left: TextureRect
var _portrait_right: TextureRect
var _name_label: Label
var _text_label: RichTextLabel
var _options_container: VBoxContainer
var _hint_label: Label
var _dialogue_box: PanelContainer

var _is_typing: bool = false
var _full_text: String = ""
var _typed_length: float = 0.0
var _current_node: Dictionary = {}

var _root: Control


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_set_visible(false)
	DialogueManager.register_ui(self)


func _build_ui() -> void:
	# 根容器铺满屏幕（默认不拦截鼠标）
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# === 立绘层（左右两侧占位色块） ===
	_portrait_left = TextureRect.new()
	_portrait_left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_portrait_left.offset_left = 40
	_portrait_left.offset_top = -250
	_portrait_left.offset_right = 340
	_portrait_left.offset_bottom = 50
	_portrait_left.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_portrait_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_left.modulate.a = 0.0
	_portrait_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_portrait_left)

	_portrait_right = TextureRect.new()
	_portrait_right.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_portrait_right.offset_left = -340
	_portrait_right.offset_top = -250
	_portrait_right.offset_right = -40
	_portrait_right.offset_bottom = 50
	_portrait_right.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_portrait_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_right.modulate.a = 0.0
	_portrait_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_portrait_right)

	# === 对话框（底部） ===
	_dialogue_box = PanelContainer.new()
	_dialogue_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_box.offset_top = -200
	_dialogue_box.offset_bottom = -10
	_dialogue_box.offset_left = 20
	_dialogue_box.offset_right = -20
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.1, 0.14, 0.92)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_color = Color(0.4, 0.5, 0.65, 0.8)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	_dialogue_box.add_theme_stylebox_override("panel", style)
	_root.add_child(_dialogue_box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_dialogue_box.add_child(vbox)

	# 说话者名字
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 18)
	_name_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	vbox.add_child(_name_label)

	# 文本区（打字机）
	_text_label = RichTextLabel.new()
	_text_label.bbcode_enabled = true
	_text_label.fit_content = true
	_text_label.custom_minimum_size = Vector2(0, 60)
	_text_label.add_theme_font_size_override("normal_font_size", 16)
	_text_label.add_theme_color_override("default_color", Color(0.9, 0.9, 0.95))
	vbox.add_child(_text_label)

	# 选项容器
	_options_container = VBoxContainer.new()
	_options_container.add_theme_constant_override("separation", 4)
	vbox.add_child(_options_container)

	# 快捷键提示
	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vbox.add_child(_hint_label)


func _process(delta: float) -> void:
	# 打字机效果
	if _is_typing:
		_typed_length += TYPE_SPEED * delta
		var char_count: int = int(_typed_length)
		if char_count >= _full_text.length():
			_text_label.text = _full_text
			_is_typing = false
			_show_hint()
		else:
			_text_label.text = _full_text.substr(0, char_count)


## 设置UI可见性（同时控制鼠标拦截）
func _set_visible(v: bool) -> void:
	visible = v
	if _root:
		_root.mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed:
		if KEY_ADVANCE.has(event.physical_keycode):
			_on_advance()
			get_viewport().set_input_as_handled()
	# 鼠标点击推进
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_advance()
		get_viewport().set_input_as_handled()


## 推进对话
func _on_advance() -> void:
	if _is_typing:
		# 跳过打字机，显示全文
		_text_label.text = _full_text
		_is_typing = false
		_show_hint()
		return
	# 当前是选项节点时不响应
	if _current_node.has("type") and _current_node.type == "choice":
		return
	DialogueManager.advance()


## 显示对话节点
func show_node(node: Dictionary) -> void:
	_current_node = node
	_set_visible(true)
	_options_container.hide()
	# 选项节点
	if node.has("type") and node.type == "choice":
		_name_label.text = ""
		_text_label.text = ""
		_show_options(node.get("options", []))
		_hint_label.text = "按 1-%d 选择" % node.options.size()
		return
	# 普通对话节点
	_name_label.text = node.get("speaker", "")
	_full_text = node.get("text", "")
	_text_label.text = ""
	_typed_length = 0.0
	_is_typing = true
	_hint_label.text = ""
	_update_portrait(node)


## 显示选项
func _show_options(options: Array) -> void:
	for child in _options_container.get_children():
		child.queue_free()
	for i in range(options.size()):
		var opt: Dictionary = options[i]
		var btn := Button.new()
		btn.text = "%d. %s" % [i + 1, opt.get("text", "")]
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.5))
		var idx := i
		btn.pressed.connect(func(): DialogueManager.choose(idx))
		_options_container.add_child(btn)
	_options_container.show()


## 更新立绘
func _update_portrait(node: Dictionary) -> void:
	var side: String = node.get("portrait_side", "")
	var speaker: String = node.get("speaker", "")
	# 隐藏两侧
	_portrait_left.modulate.a = 0.0
	_portrait_right.modulate.a = 0.0
	# 加载头像纹理
	var tex_path: String = PORTRAITS.get(speaker, "")
	if tex_path == "":
		return
	var tex := load(tex_path) as Texture2D
	if tex == null:
		return
	# 根据说话位置显示
	if side == "left":
		_portrait_left.texture = tex
		_portrait_left.modulate.a = 1.0
		_portrait_right.texture = null
	elif side == "right":
		_portrait_right.texture = tex
		_portrait_right.modulate.a = 1.0
		_portrait_left.texture = null


## 显示快捷键提示
func _show_hint() -> void:
	_hint_label.text = "[空格/点击] 继续"


## 数字键选择选项
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed:
		if _current_node.has("type") and _current_node.type == "choice":
			var options: Array = _current_node.get("options", [])
			for i in range(options.size()):
				if event.physical_keycode == KEY_1 + i:
					DialogueManager.choose(i)
					get_viewport().set_input_as_handled()
