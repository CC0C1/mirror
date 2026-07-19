extends CanvasLayer
## 菜单收纳组 - 统一管理所有非操作UI入口（autoload）
## 右上角菜单按钮，点击展开功能入口面板（角色/背包/技能/任务/商店/衣柜/设置）
## 每个功能面板独立显示，ESC或点击外部关闭

signal menu_opened(menu_name: String)
signal menu_closed(menu_name: String)

const InventoryUI = preload("res://scripts/InventoryUI.gd")
const QuestLogUI = preload("res://scripts/QuestLogUI.gd")

# 菜单定义：名称 → 显示名
const MENU_DEFS: Dictionary = {
	"inventory": "背包",
	"skills": "技能",
	"quest_log": "任务",
	"character": "角色",
	"shop": "商店",
	"wardrobe": "衣柜",
	"settings": "设置",
}

var _toggle_btn: Button
var _hub_panel: PanelContainer
var _hub_container: VBoxContainer
var _content_panel: PanelContainer
var _content_container: VBoxContainer
var _current_menu: String = ""
var _is_hub_open: bool = false
var _is_paused: bool = false
var _is_main_menu: bool = false
var _pause_panel: PanelContainer
var _settings_panel: PanelContainer
var _prev_esc: bool = false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _process(_delta: float) -> void:
	# ESC：有菜单关菜单，无菜单则暂停/恢复
	var esc_pressed := Input.is_physical_key_pressed(KEY_ESCAPE)
	if esc_pressed and not _prev_esc:
		if _current_menu != "":
			close_current_menu()
		elif _is_hub_open:
			_toggle_hub()
		elif _settings_panel != null and _settings_panel.visible:
			_settings_panel.visible = false
		elif _is_main_menu:
			pass  # 主菜单时ESC不触发暂停
		elif not DialogueManager.is_active() and not _is_paused:
			_pause_game()
		elif _is_paused:
			_resume_game()
	_prev_esc = esc_pressed


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# === 右上角菜单按钮 ===
	_toggle_btn = Button.new()
	_toggle_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toggle_btn.offset_left = -50
	_toggle_btn.offset_right = -12
	_toggle_btn.offset_top = 12
	_toggle_btn.offset_bottom = 44
	_toggle_btn.text = "≡"
	_toggle_btn.add_theme_font_size_override("font_size", 20)
	_toggle_btn.pressed.connect(_toggle_hub)
	root.add_child(_toggle_btn)

	# === 收纳组面板（功能入口列表） ===
	_hub_panel = PanelContainer.new()
	_hub_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hub_panel.offset_left = -130
	_hub_panel.offset_right = -12
	_hub_panel.offset_top = 50
	_hub_panel.offset_bottom = 50 + MENU_DEFS.size() * 36 + 16
	var hub_style := StyleBoxFlat.new()
	hub_style.bg_color = Color(0.1, 0.12, 0.18, 0.96)
	hub_style.border_width_top = 1
	hub_style.border_width_bottom = 1
	hub_style.border_width_left = 1
	hub_style.border_width_right = 1
	hub_style.border_color = Color(0.4, 0.5, 0.65, 0.7)
	hub_style.corner_radius_top_left = 4
	hub_style.corner_radius_top_right = 4
	hub_style.corner_radius_bottom_left = 4
	hub_style.corner_radius_bottom_right = 4
	hub_style.content_margin_left = 8
	hub_style.content_margin_right = 8
	hub_style.content_margin_top = 8
	hub_style.content_margin_bottom = 8
	_hub_panel.add_theme_stylebox_override("panel", hub_style)
	_hub_panel.visible = false
	root.add_child(_hub_panel)

	_hub_container = VBoxContainer.new()
	_hub_container.add_theme_constant_override("separation", 4)
	_hub_panel.add_child(_hub_container)

	# 创建功能入口按钮
	for menu_name: String in MENU_DEFS:
		var btn := Button.new()
		btn.text = MENU_DEFS[menu_name]
		btn.add_theme_font_size_override("font_size", 14)
		btn.custom_minimum_size = Vector2(100, 30)
		var captured_name: String = menu_name
		btn.pressed.connect(func(): _open_menu(captured_name))
		_hub_container.add_child(btn)

	# === 内容面板（显示选中菜单的内容） ===
	_content_panel = PanelContainer.new()
	_content_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content_panel.offset_left = 80
	_content_panel.offset_right = -80
	_content_panel.offset_top = 80
	_content_panel.offset_bottom = -80
	var content_style := StyleBoxFlat.new()
	content_style.bg_color = Color(0.08, 0.1, 0.14, 0.97)
	content_style.border_width_top = 2
	content_style.border_width_bottom = 2
	content_style.border_width_left = 2
	content_style.border_width_right = 2
	content_style.border_color = Color(0.4, 0.5, 0.65, 0.8)
	content_style.corner_radius_top_left = 6
	content_style.corner_radius_top_right = 6
	content_style.corner_radius_bottom_left = 6
	content_style.corner_radius_bottom_right = 6
	content_style.content_margin_left = 20
	content_style.content_margin_right = 20
	content_style.content_margin_top = 16
	content_style.content_margin_bottom = 16
	_content_panel.add_theme_stylebox_override("panel", content_style)
	_content_panel.visible = false
	root.add_child(_content_panel)

	_content_container = VBoxContainer.new()
	_content_container.add_theme_constant_override("separation", 8)
	_content_panel.add_child(_content_container)

	# === 暂停面板 ===
	_build_pause_panel()
	# === 设置面板 ===
	_build_settings_panel()


## 构建暂停面板
func _build_pause_panel() -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -120
	_pause_panel.offset_right = 120
	_pause_panel.offset_top = -140
	_pause_panel.offset_bottom = 140
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.1, 0.14, 0.98)
	style.border_width_top = 2; style.border_width_bottom = 2
	style.border_width_left = 2; style.border_width_right = 2
	style.border_color = Color(0.4, 0.5, 0.65, 0.8)
	style.corner_radius_top_left = 6; style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6; style.corner_radius_bottom_right = 6
	style.content_margin_left = 20; style.content_margin_right = 20
	style.content_margin_top = 16; style.content_margin_bottom = 16
	_pause_panel.add_theme_stylebox_override("panel", style)
	_pause_panel.visible = false
	root_get().add_child(_pause_panel)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	_pause_panel.add_child(vbox)
	var title := Label.new()
	title.text = "已暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	vbox.add_child(title)
	for btn_text in ["继续游戏", "保存进度", "设置", "回标题画面", "退出游戏"]:
		var btn := Button.new()
		btn.text = btn_text
		btn.custom_minimum_size = Vector2(180, 36)
		btn.add_theme_font_size_override("font_size", 15)
		var captured: String = btn_text
		btn.pressed.connect(func(): _on_pause_button(captured))
		vbox.add_child(btn)


## 构建设置面板
func _build_settings_panel() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_settings_panel.offset_left = -180
	_settings_panel.offset_right = 180
	_settings_panel.offset_top = -120
	_settings_panel.offset_bottom = 120
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.1, 0.14, 0.98)
	style.border_width_top = 2; style.border_width_bottom = 2
	style.border_width_left = 2; style.border_width_right = 2
	style.border_color = Color(0.4, 0.5, 0.65, 0.8)
	style.corner_radius_top_left = 6; style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6; style.corner_radius_bottom_right = 6
	style.content_margin_left = 20; style.content_margin_right = 20
	style.content_margin_top = 16; style.content_margin_bottom = 16
	_settings_panel.add_theme_stylebox_override("panel", style)
	_settings_panel.visible = false
	root_get().add_child(_settings_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_settings_panel.add_child(vbox)
	var title := Label.new()
	title.text = "设置"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	vbox.add_child(title)
	# 音量滑块（待AudioManager接入后生效）
	_add_volume_slider(vbox, "主音量", "Master")
	_add_volume_slider(vbox, "音乐", "BGM")
	_add_volume_slider(vbox, "音效", "SFX")
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(100, 32)
	close.pressed.connect(func(): _settings_panel.visible = false)
	vbox.add_child(close)


## 添加音量滑块
func _add_volume_slider(parent: Container, label_text: String, bus_name: String) -> void:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(80, 0)
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = -40
	slider.max_value = 6
	slider.value = 0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 尝试设置总线音量（若总线存在）
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx >= 0:
		slider.value = AudioServer.get_bus_volume_db(bus_idx)
		slider.value_changed.connect(func(v: float):
			AudioServer.set_bus_volume_db(bus_idx, v))
	row.add_child(slider)
	parent.add_child(row)


## 暂停按钮回调
func _on_pause_button(action: String) -> void:
	match action:
		"继续游戏":
			_resume_game()
		"保存进度":
			SaveManager.save_game()
		"设置":
			_settings_panel.visible = true
		"回标题画面":
			_resume_game()
			show_main_menu()
		"退出游戏":
			get_tree().quit()


## 暂停游戏
func _pause_game() -> void:
	_is_paused = true
	get_tree().paused = true
	_pause_panel.visible = true


## 恢复游戏
func _resume_game() -> void:
	_is_paused = false
	get_tree().paused = false
	_pause_panel.visible = false
	if _settings_panel != null:
		_settings_panel.visible = false


## 显示主菜单（标题画面）
func show_main_menu() -> void:
	get_tree().paused = true
	_is_paused = false
	_is_main_menu = true
	if _pause_panel:
		_pause_panel.visible = false
	_build_main_menu()


## 隐藏主菜单
func hide_main_menu() -> void:
	_is_main_menu = false
	get_tree().paused = false
	var existing := find_child("MainMenuPanel", true, false)
	if existing:
		existing.queue_free()


## 构建主菜单面板
func _build_main_menu() -> void:
	# 若已存在则先移除
	var existing := find_child("MainMenuPanel", true, false)
	if existing:
		existing.queue_free()
	var panel := PanelContainer.new()
	panel.name = "MainMenuPanel"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.07, 0.11, 0.99)
	panel.add_theme_stylebox_override("panel", bg)
	root_get().add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "镜渊词场"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	vbox.add_child(title)
	var sub := Label.new()
	sub.text = "以词为刃，破镜而出"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75))
	sub.add_theme_font_size_override("font_size", 14)
	vbox.add_child(sub)
	# 继续游戏（有存档时显示）
	if SaveManager.has_save():
		var btn_continue := Button.new()
		btn_continue.text = "继续游戏"
		btn_continue.custom_minimum_size = Vector2(200, 40)
		btn_continue.add_theme_font_size_override("font_size", 16)
		btn_continue.pressed.connect(_on_new_game)
		btn_continue.pressed.connect(SaveManager.load_game)
		vbox.add_child(btn_continue)
	# 新游戏
	var btn_new := Button.new()
	btn_new.text = "新游戏"
	btn_new.custom_minimum_size = Vector2(200, 40)
	btn_new.add_theme_font_size_override("font_size", 16)
	btn_new.pressed.connect(_on_new_game)
	vbox.add_child(btn_new)
	# 设置
	var btn_settings := Button.new()
	btn_settings.text = "设置"
	btn_settings.custom_minimum_size = Vector2(200, 40)
	btn_settings.add_theme_font_size_override("font_size", 16)
	btn_settings.pressed.connect(func(): _settings_panel.visible = true)
	vbox.add_child(btn_settings)
	# 退出
	var btn_quit := Button.new()
	btn_quit.text = "退出游戏"
	btn_quit.custom_minimum_size = Vector2(200, 40)
	btn_quit.add_theme_font_size_override("font_size", 16)
	btn_quit.pressed.connect(get_tree().quit)
	vbox.add_child(btn_quit)


## 新游戏：重置状态并加载主场景
func _on_new_game() -> void:
	hide_main_menu()
	# 确保加载Village场景
	if get_tree().current_scene == null or get_tree().current_scene.name != "Village":
		get_tree().change_scene_to_file("res://scenes/Village.tscn")


## 获取root节点（MenuHub的直接子Control）
func root_get() -> Control:
	for child in get_children():
		if child is Control:
			return child
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	return root


## 切换收纳组面板
func _toggle_hub() -> void:
	_is_hub_open = not _is_hub_open
	_hub_panel.visible = _is_hub_open


## 打开指定菜单
func _open_menu(menu_name: String) -> void:
	# 关闭收纳组
	_is_hub_open = false
	_hub_panel.visible = false
	# 清空内容
	for child in _content_container.get_children():
		child.queue_free()
	_current_menu = menu_name
	# 标题栏
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_BEGIN
	var title := Label.new()
	title.text = MENU_DEFS.get(menu_name, menu_name)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.pressed.connect(close_current_menu)
	header.add_child(close_btn)
	_content_container.add_child(header)
	# 分隔线
	var sep := HSeparator.new()
	_content_container.add_child(sep)
	# 加载菜单内容
	var has_content: bool = false
	if menu_name == "inventory":
		var inv_ui := InventoryUI.new()
		inv_ui.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inv_ui.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content_container.add_child(inv_ui)
		has_content = true
	elif menu_name == "quest_log":
		var quest_ui := QuestLogUI.new()
		quest_ui.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quest_ui.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content_container.add_child(quest_ui)
		has_content = true
	if not has_content:
		# 占位内容
		var placeholder := Label.new()
		placeholder.text = "【%s】功能开发中…" % MENU_DEFS.get(menu_name, menu_name)
		placeholder.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
		placeholder.add_theme_font_size_override("font_size", 16)
		_content_container.add_child(placeholder)
	# 显示面板
	_content_panel.visible = true
	menu_opened.emit(menu_name)


## 关闭当前菜单
func close_current_menu() -> void:
	if _current_menu == "":
		return
	var closed := _current_menu
	_current_menu = ""
	_content_panel.visible = false
	for child in _content_container.get_children():
		child.queue_free()
	menu_closed.emit(closed)


## 快捷键切换菜单（已打开则关闭，未打开则打开）
func toggle_menu_by_shortcut(menu_name: String) -> void:
	if _current_menu == menu_name:
		close_current_menu()
	elif _current_menu != "":
		close_current_menu()
		_open_menu(menu_name)
	else:
		_open_menu(menu_name)


## 外部系统注入菜单内容（供背包/技能等系统填充自己的UI）
func set_menu_content(menu_name: String, content: Control) -> void:
	if _current_menu != menu_name:
		return
	for child in _content_container.get_children():
		child.queue_free()
	_content_container.add_child(content)
