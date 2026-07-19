extends CanvasLayer
## 游戏UI - HP条、词场配置面板、属性显示、状态提示

# UI 控件引用
var player_hp_bar: ProgressBar
var player_hp_label: Label
var enemy_hp_bar: ProgressBar
var enemy_hp_label: Label
var stats_label: Label
var word_list_container: VBoxContainer
var available_words_container: VBoxContainer
var state_label: Label
var hint_label: Label
var panel: Panel

var _prev_tab: bool = false
var _prev_q: bool = false
var _prev_i: bool = false
var _prev_c: bool = false

# 通知Toast容器
var toast_container: VBoxContainer

# 药剂UI
var flask_slots: Array = []
var flash_rect: ColorRect
var flash_label: Label
const MAX_FLASKS: int = 5

# 技能栏UI（占位）
var skill_slots: Array = []
var skill_cd_labels: Array = []
const SKILL_KEYS: Array[String] = ["U", "I", "O", "P"]
const SKILL_SLOT_NAMES: Array[String] = ["技1", "技2", "技3", "技4"]


func _ready() -> void:
	_create_ui()
	# 连接信号
	GameManager.state_changed.connect(_on_state_changed)
	WordField.words_changed.connect(_on_words_changed)
	WordField.stats_recalculated.connect(_on_stats_recalculated)
	# 连接 HP 信号
	await get_tree().process_frame
	if GameManager.player_node:
		GameManager.player_node.hp_changed.connect(_on_player_hp_changed)
	if GameManager.enemy_node:
		GameManager.enemy_node.hp_changed.connect(_on_enemy_hp_changed)
	# 药剂信号
	if GameManager.player_node:
		GameManager.player_node.flask_changed.connect(_on_flask_changed)
		GameManager.player_node.flask_used.connect(_on_flask_used)
		GameManager.player_node.skill_cast.connect(_on_skill_cast)
		_on_flask_changed(GameManager.player_node.flask_count)
	# 初始更新
	_on_words_changed()
	_on_stats_recalculated(WordField.get_stats())
	_on_state_changed(GameManager.current_state)
	# 村舍场景自动进入战斗状态（允许移动和攻击）
	if GameManager.current_state == GameManager.State.PREPARE:
		GameManager.change_state(GameManager.State.BATTLE)


func _create_ui() -> void:
	# === 底部栏：HP/MP条 ===
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	top_bar.offset_top = -90
	top_bar.offset_bottom = -8
	top_bar.offset_left = 8
	top_bar.offset_right = -8
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(top_bar)

	# 玩家HP
	var player_hp_box := VBoxContainer.new()
	player_hp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_hp_label = Label.new()
	player_hp_label.text = "玩家 HP: 100/100"
	player_hp_label.add_theme_color_override("font_color", Color.WHITE)
	top_bar.add_child(player_hp_box)
	player_hp_box.add_child(player_hp_label)
	player_hp_bar = ProgressBar.new()
	player_hp_bar.min_value = 0
	player_hp_bar.max_value = 100
	player_hp_bar.value = 100
	player_hp_bar.custom_minimum_size = Vector2(200, 20)
	player_hp_bar.modulate = Color(0.3, 0.8, 0.3)
	player_hp_box.add_child(player_hp_bar)

	# 敌人HP
	var enemy_hp_box := VBoxContainer.new()
	enemy_hp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_hp_label = Label.new()
	enemy_hp_label.text = "Boss HP: 150/150"
	enemy_hp_label.add_theme_color_override("font_color", Color.WHITE)
	enemy_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_bar.add_child(enemy_hp_box)
	enemy_hp_box.add_child(enemy_hp_label)
	enemy_hp_bar = ProgressBar.new()
	enemy_hp_bar.min_value = 0
	enemy_hp_bar.max_value = 150
	enemy_hp_bar.value = 150
	enemy_hp_bar.custom_minimum_size = Vector2(200, 20)
	enemy_hp_bar.modulate = Color(0.8, 0.3, 0.3)
	enemy_hp_box.add_child(enemy_hp_bar)

	# === 右上角：属性面板 ===
	var stats_panel := Panel.new()
	stats_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stats_panel.offset_top = 50
	stats_panel.offset_right = -8
	stats_panel.offset_left = -180
	stats_panel.custom_minimum_size = Vector2(180, 140)
	add_child(stats_panel)
	var stats_margin := MarginContainer.new()
	stats_margin.offset_left = 8
	stats_margin.offset_top = 8
	stats_margin.offset_right = -8
	stats_margin.offset_bottom = -8
	stats_panel.add_child(stats_margin)
	stats_label = Label.new()
	stats_label.text = "属性面板"
	stats_label.add_theme_color_override("font_color", Color.WHITE)
	stats_label.add_theme_font_size_override("font_size", 13)
	stats_margin.add_child(stats_label)

	# === 底部：词场配置面板 ===
	panel = Panel.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -160
	panel.offset_bottom = 0
	panel.offset_left = 0
	panel.offset_right = 0
	add_child(panel)

	var bottom_hbox := HBoxContainer.new()
	bottom_hbox.offset_left = 12
	bottom_hbox.offset_top = 8
	bottom_hbox.offset_right = -12
	bottom_hbox.offset_bottom = -8
	panel.add_child(bottom_hbox)

	# 左侧：当前词场
	var left_box := VBoxContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_hbox.add_child(left_box)
	var left_title := Label.new()
	left_title.text = "当前词场（点击移除）"
	left_title.add_theme_color_override("font_color", Color(0.5, 0.8, 1.0))
	left_box.add_child(left_title)
	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.add_child(left_scroll)
	word_list_container = VBoxContainer.new()
	word_list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.add_child(word_list_container)

	# 右侧：可用词库
	var right_box := VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_hbox.add_child(right_box)
	var right_title := Label.new()
	right_title.text = "词库（点击添加）"
	right_title.add_theme_color_override("font_color", Color(0.5, 0.8, 1.0))
	right_box.add_child(right_title)
	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_child(right_scroll)
	available_words_container = VBoxContainer.new()
	available_words_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.add_child(available_words_container)

	# === 中央：状态提示 ===
	state_label = Label.new()
	state_label.set_anchors_preset(Control.PRESET_CENTER)
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	state_label.add_theme_font_size_override("font_size", 36)
	state_label.add_theme_color_override("font_color", Color.YELLOW)
	state_label.text = ""
	add_child(state_label)

	# === 底部提示 ===
	hint_label = Label.new()
	hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.offset_bottom = -205
	hint_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	hint_label.text = "A/D移动 空格跳跃(二段) J攻击 L/Shift冲刺 U I O P技能 E交互 | 词场面板点击配置词"
	add_child(hint_label)

	# === 左下角：药剂栏（POE风格） ===
	var flask_box := VBoxContainer.new()
	flask_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	flask_box.offset_left = 12
	flask_box.offset_bottom = -8
	flask_box.offset_top = -66
	add_child(flask_box)
	var flask_title := Label.new()
	flask_title.text = "药剂（HP<35%%自动）"
	flask_title.add_theme_color_override("font_color", Color(0.4, 0.9, 0.5))
	flask_title.add_theme_font_size_override("font_size", 12)
	flask_box.add_child(flask_title)
	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 6)
	flask_box.add_child(slots_row)
	for i in range(MAX_FLASKS):
		var slot := ColorRect.new()
		slot.custom_minimum_size = Vector2(26, 26)
		slot.color = Color(0.15, 0.3, 0.18)
		slots_row.add_child(slot)
		flask_slots.append(slot)

	# === 右下角：技能栏（占位，文字显示） ===
	var skill_box := VBoxContainer.new()
	skill_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skill_box.offset_right = -12
	skill_box.offset_bottom = -8
	skill_box.offset_top = -80
	add_child(skill_box)
	var skill_title := Label.new()
	skill_title.text = "技能（占位）"
	skill_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skill_title.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
	skill_title.add_theme_font_size_override("font_size", 12)
	skill_box.add_child(skill_title)
	var skill_row := HBoxContainer.new()
	skill_row.add_theme_constant_override("separation", 6)
	skill_row.alignment = BoxContainer.ALIGNMENT_END
	skill_box.add_child(skill_row)
	for i in range(SKILL_SLOT_NAMES.size()):
		var slot_container := VBoxContainer.new()
		slot_container.alignment = BoxContainer.ALIGNMENT_CENTER
		skill_row.add_child(slot_container)
		var slot_bg := ColorRect.new()
		slot_bg.custom_minimum_size = Vector2(44, 44)
		slot_bg.color = Color(0.2, 0.18, 0.12)
		slot_container.add_child(slot_bg)
		skill_slots.append(slot_bg)
		var slot_label := Label.new()
		slot_label.text = "%s\n[%s]" % [SKILL_SLOT_NAMES[i], SKILL_KEYS[i]]
		slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_label.add_theme_font_size_override("font_size", 11)
		slot_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
		slot_label.position = Vector2(0, 6)
		slot_label.size = Vector2(44, 44)
		slot_bg.add_child(slot_label)
		var cd_label := Label.new()
		cd_label.text = ""
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_label.add_theme_font_size_override("font_size", 12)
		cd_label.add_theme_color_override("font_color", Color.WHITE)
		slot_container.add_child(cd_label)
		skill_cd_labels.append(cd_label)

	# === 全屏闪光层（药剂触发反馈） ===
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(0.4, 1.0, 0.4, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash_rect)

	# === 药剂触发中央提示 ===
	flash_label = Label.new()
	flash_label.set_anchors_preset(Control.PRESET_CENTER)
	flash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flash_label.add_theme_font_size_override("font_size", 32)
	flash_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
	flash_label.text = ""
	add_child(flash_label)

	# 任务日志面板（Tab切换）
	_build_toast_container()
	# 对接任务信号
	QuestManager.quest_accepted.connect(_on_quest_accepted)
	QuestManager.quest_completed.connect(_on_quest_completed)


## 稀有度颜色（POE风格：normal白/magic蓝/rare金）
func _rarity_color(rarity: String) -> Color:
	match rarity:
		"magic":
			return Color(0.4, 0.6, 1.0)
		"rare":
			return Color(0.95, 0.75, 0.3)
		_:
			return Color(0.9, 0.9, 0.9)


## 更新当前词场显示
func _on_words_changed() -> void:
	# 清空当前词列表
	for child in word_list_container.get_children():
		child.queue_free()
	# 显示当前词场中的词
	var current_words := WordField.get_words()
	if current_words.is_empty():
		var empty_label := Label.new()
		empty_label.text = "（空）点击右侧添加词"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		word_list_container.add_child(empty_label)
	else:
		for word in current_words:
			var btn := Button.new()
			btn.text = "[%s] %s - %s" % [word.get("rarity", "normal").substr(0, 1).to_upper(), word["name"], word["description"]]
			btn.add_theme_font_size_override("font_size", 12)
			btn.add_theme_color_override("font_color", _rarity_color(word.get("rarity", "normal")))
			btn.pressed.connect(func(): WordField.remove_word(word["id"]))
			word_list_container.add_child(btn)
	# 更新可用词库
	_update_available_words()


## 更新可用词库
func _update_available_words() -> void:
	for child in available_words_container.get_children():
		child.queue_free()
	var current_ids := WordField.get_word_ids()
	var all_words := WordSystem.get_all_words()
	for word in all_words:
		var is_added := current_ids.has(word["id"])
		var btn := Button.new()
		btn.text = "[%s] %s - %s" % [word.get("rarity", "normal").substr(0, 1).to_upper(), word["name"], word["description"]]
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", _rarity_color(word.get("rarity", "normal")))
		if is_added:
			btn.disabled = true
			btn.modulate = Color(0.4, 0.4, 0.4)
		else:
			btn.pressed.connect(func(): WordField.add_word(word["id"]))
		available_words_container.add_child(btn)


## 更新属性显示
func _on_stats_recalculated(new_stats: Dictionary) -> void:
	var s := new_stats
	stats_label.text = "生命: %.0f\n移速: %.0f\n攻击: %.0f\n攻速: %.1f\n暴击: %.0f%%\n暴伤: %.0f%%\n减伤: %.0f%%\n回复: %.1f/s" % [
		s.get("max_hp", 0),
		s.get("movement_speed", 0),
		s.get("attack_damage", 0),
		s.get("attack_speed", 1),
		s.get("crit_chance", 0),
		s.get("crit_damage", 0),
		s.get("damage_reduction", 0),
		s.get("hp_regen", 0),
	]


## 玩家HP更新
func _on_player_hp_changed(current: float, maximum: float) -> void:
	var old := player_hp_bar.value
	player_hp_bar.max_value = maximum
	player_hp_bar.value = current
	player_hp_label.text = "玩家 HP: %d/%d" % [int(current), int(maximum)]
	if current < old - 0.5:
		_flash_bar(player_hp_bar, Color(1, 0.2, 0.2), Color(0.3, 0.8, 0.3))


## 敌人HP更新
func _on_enemy_hp_changed(current: float, maximum: float) -> void:
	var old := enemy_hp_bar.value
	enemy_hp_bar.max_value = maximum
	enemy_hp_bar.value = current
	enemy_hp_label.text = "Boss HP: %d/%d" % [int(current), int(maximum)]
	if current < old - 0.5:
		_flash_bar(enemy_hp_bar, Color(1, 0.5, 0.5), Color(0.8, 0.3, 0.3))


## HP条受击闪红动画
func _flash_bar(bar: ProgressBar, flash_color: Color, normal_color: Color) -> void:
	bar.modulate = flash_color
	var tween := bar.create_tween()
	tween.tween_property(bar, "modulate", normal_color, 0.3)


## 药剂数量更新（POE风格槽位亮灭）
func _on_flask_changed(count: int) -> void:
	for i in range(MAX_FLASKS):
		if i < count:
			flask_slots[i].color = Color(0.4, 1.0, 0.4)
		else:
			flask_slots[i].color = Color(0.15, 0.3, 0.18)


## 药剂自动触发强反馈（弥补自动化缺失的手感）
func _on_flask_used() -> void:
	# 全屏闪绿
	flash_rect.color = Color(0.4, 1.0, 0.4, 0.35)
	var tween := flash_rect.create_tween()
	tween.tween_property(flash_rect, "color:a", 0.0, 0.4)
	# 中央大字提示
	flash_label.text = "药剂！"
	flash_label.modulate = Color(1, 1, 1, 1)
	var t2 := flash_label.create_tween()
	t2.tween_property(flash_label, "scale", Vector2(1.3, 1.3), 0.15).as_relative()
	t2.tween_property(flash_label, "scale", Vector2.ONE, 0.15)
	t2.tween_interval(0.3)
	t2.tween_property(flash_label, "modulate:a", 0.0, 0.3)
	t2.tween_callback(func():
		flash_label.text = ""
		flash_label.modulate = Color(0.4, 1.0, 0.4))


## 技能释放反馈（占位：槽位闪烁 + 中央提示）
func _on_skill_cast(slot: int) -> void:
	# 槽位闪亮
	var bg: ColorRect = skill_slots[slot]
	var orig: Color = bg.color
	bg.color = Color(0.95, 0.85, 0.5)
	var tw := bg.create_tween()
	tw.tween_property(bg, "color", orig, 0.3)
	# 中央占位提示（复用 flash_label，颜色用技能金）
	flash_label.text = "%s（未实装）" % SKILL_SLOT_NAMES[slot]
	flash_label.modulate = Color(1, 1, 1, 1)
	var t2 := flash_label.create_tween()
	t2.tween_property(flash_label, "scale", Vector2(1.2, 1.2), 0.12).as_relative()
	t2.tween_property(flash_label, "scale", Vector2.ONE, 0.12)
	t2.tween_interval(0.4)
	t2.tween_property(flash_label, "modulate:a", 0.0, 0.25)
	t2.tween_callback(func():
		flash_label.text = ""
		flash_label.modulate = Color(0.4, 1.0, 0.4))


## 每帧更新技能冷却显示
func _update_skill_cooldowns() -> void:
	var player := GameManager.player_node
	if not player:
		return
	for i in range(SKILL_SLOT_NAMES.size()):
		var ratio: float = player.get_skill_cooldown_ratio(i)
		if ratio > 0.0:
			skill_cd_labels[i].text = "%.1f" % (player.skill_cooldowns[i])
			skill_slots[i].modulate = Color(0.4, 0.4, 0.4)
		else:
			skill_cd_labels[i].text = ""
			skill_slots[i].modulate = Color.WHITE


## 构建通知Toast容器（屏幕顶部居中）
func _build_toast_container() -> void:
	toast_container = VBoxContainer.new()
	toast_container.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_container.offset_left = 0
	toast_container.offset_right = 0
	toast_container.offset_top = 60
	toast_container.offset_bottom = 200
	toast_container.alignment = BoxContainer.ALIGNMENT_CENTER
	toast_container.add_theme_constant_override("separation", 6)
	toast_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_container)


## 显示通知Toast
func show_toast(text: String, color: Color = Color(0.95, 0.85, 0.5)) -> void:
	var toast := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.18, 0.95)
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_color = color
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	toast.add_theme_stylebox_override("panel", style)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", color)
	toast.add_child(label)
	toast_container.add_child(toast)
	# 滑入+停留+淡出动画
	toast.modulate.a = 0.0
	toast.position.y = -20
	var tween := toast.create_tween()
	tween.tween_property(toast, "modulate:a", 1.0, 0.2)
	tween.parallel().tween_property(toast, "position:y", 0.0, 0.2)
	tween.tween_interval(2.5)
	tween.tween_property(toast, "modulate:a", 0.0, 0.5)
	tween.tween_callback(toast.queue_free)


## 任务接受通知
func _on_quest_accepted(quest_id: String) -> void:
	var quest: Dictionary = QuestManager._quests.get(quest_id, {})
	var title: String = quest.get("title", quest_id)
	show_toast("接到任务：" + title, Color(0.95, 0.85, 0.5))


## 任务完成通知
func _on_quest_completed(quest_id: String) -> void:
	var quest: Dictionary = QuestManager._quests.get(quest_id, {})
	var title: String = quest.get("title", quest_id)
	show_toast("任务完成：" + title, Color(0.5, 0.9, 0.5))


## 游戏状态变化
func _on_state_changed(new_state: GameManager.State) -> void:
	match new_state:
		GameManager.State.PREPARE:
			state_label.text = "配置词场后开始战斗"
			panel.visible = true
		GameManager.State.BATTLE:
			state_label.text = ""
			panel.visible = false
		GameManager.State.VICTORY:
			state_label.text = "胜利！按R重启"
			panel.visible = true
		GameManager.State.DEFEAT:
			state_label.text = "失败...按R重启"
			panel.visible = true


func _process(_delta: float) -> void:
	# R键重启
	if Input.is_action_just_pressed("restart"):
		GameManager.restart()
	# Tab键切换操控角色
	if Input.is_physical_key_pressed(KEY_TAB) and not _prev_tab:
		CharacterManager.switch_next()
	_prev_tab = Input.is_physical_key_pressed(KEY_TAB)
	# 快捷键打开收纳组菜单
	if Input.is_physical_key_pressed(KEY_Q) and not _prev_q:
		MenuHub.toggle_menu_by_shortcut("quest_log")
	_prev_q = Input.is_physical_key_pressed(KEY_Q)
	if Input.is_physical_key_pressed(KEY_I) and not _prev_i:
		MenuHub.toggle_menu_by_shortcut("inventory")
	_prev_i = Input.is_physical_key_pressed(KEY_I)
	if Input.is_physical_key_pressed(KEY_C) and not _prev_c:
		MenuHub.toggle_menu_by_shortcut("character")
	_prev_c = Input.is_physical_key_pressed(KEY_C)
	# 配置阶段按空格开始战斗
	if GameManager.current_state == GameManager.State.PREPARE:
		if Input.is_action_just_pressed("start_battle"):
			GameManager.change_state(GameManager.State.BATTLE)
	# 技能冷却显示
	_update_skill_cooldowns()



