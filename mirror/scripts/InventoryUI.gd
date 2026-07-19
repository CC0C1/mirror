extends Control
## 背包UI - 图标网格+点击展示详情+装备/使用按钮
## 由 MenuHub 调用显示

const CATEGORIES: Array = [
	{"id": "all", "name": "全部"},
	{"id": "weapon", "name": "武器"},
	{"id": "armor", "name": "防具"},
	{"id": "consumable", "name": "消耗品"},
	{"id": "skill_word", "name": "技能词"},
	{"id": "key_item", "name": "关键道具"},
	{"id": "material", "name": "材料"},
]

var _current_category: String = "all"
var _grid_container: GridContainer
var _detail_panel: VBoxContainer
var _detail_name: Label
var _detail_desc: RichTextLabel
var _detail_stats: Label
var _action_btn: Button
var _equip_status_label: Label
var _current_entry: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(640, 420)
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var main_hbox := HBoxContainer.new()
	main_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_hbox.add_theme_constant_override("separation", 12)
	add_child(main_hbox)

	# === 左侧：装备状态+分类+网格 ===
	var left_vbox := VBoxContainer.new()
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_theme_constant_override("separation", 8)
	main_hbox.add_child(left_vbox)

	# 装备状态
	_equip_status_label = Label.new()
	_equip_status_label.add_theme_font_size_override("font_size", 13)
	_equip_status_label.add_theme_color_override("font_color", Color(0.6, 0.8, 0.6))
	left_vbox.add_child(_equip_status_label)

	# 分类标签栏
	var cat_hbox := HBoxContainer.new()
	cat_hbox.add_theme_constant_override("separation", 4)
	for cat in CATEGORIES:
		var btn := Button.new()
		btn.text = cat.name
		btn.add_theme_font_size_override("font_size", 12)
		btn.custom_minimum_size = Vector2(56, 28)
		var captured_id: String = cat.id
		btn.pressed.connect(func():
			_current_category = captured_id
			_refresh())
		cat_hbox.add_child(btn)
	left_vbox.add_child(cat_hbox)

	# 物品网格（滚动）
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.add_child(scroll)
	_grid_container = GridContainer.new()
	_grid_container.columns = 5
	_grid_container.add_theme_constant_override("h_separation", 6)
	_grid_container.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid_container)

	# === 右侧：详情面板 ===
	_detail_panel = VBoxContainer.new()
	_detail_panel.custom_minimum_size = Vector2(240, 0)
	_detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_panel.add_theme_constant_override("separation", 6)
	main_hbox.add_child(_detail_panel)

	_detail_name = Label.new()
	_detail_name.add_theme_font_size_override("font_size", 18)
	_detail_name.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	_detail_panel.add_child(_detail_name)

	var type_sep := HSeparator.new()
	_detail_panel.add_child(type_sep)

	_detail_desc = RichTextLabel.new()
	_detail_desc.bbcode_enabled = true
	_detail_desc.fit_content = true
	_detail_desc.custom_minimum_size = Vector2(0, 60)
	_detail_desc.add_theme_font_size_override("normal_font_size", 14)
	_detail_desc.add_theme_color_override("default_color", Color(0.85, 0.88, 0.95))
	_detail_panel.add_child(_detail_desc)

	_detail_stats = Label.new()
	_detail_stats.add_theme_font_size_override("font_size", 13)
	_detail_stats.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	_detail_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_stats.custom_minimum_size = Vector2(0, 40)
	_detail_panel.add_child(_detail_stats)

	# 空白填充
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_panel.add_child(spacer)

	# 操作按钮
	_action_btn = Button.new()
	_action_btn.text = "操作"
	_action_btn.add_theme_font_size_override("font_size", 15)
	_action_btn.custom_minimum_size = Vector2(0, 36)
	_action_btn.visible = false
	_action_btn.pressed.connect(_on_action_pressed)
	_detail_panel.add_child(_action_btn)


func _refresh() -> void:
	for child in _grid_container.get_children():
		child.queue_free()
	_update_equip_status()
	var items: Array
	if _current_category == "all":
		items = InventoryManager.get_all_items()
	else:
		items = InventoryManager.get_items_by_type(_current_category)
	if items.is_empty():
		var empty := Label.new()
		empty.text = "（空）"
		empty.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
		_grid_container.add_child(empty)
		_show_empty_detail()
		return
	for entry in items:
		_create_item_icon(entry)
	# 默认不选中，清空详情
	_show_empty_detail()


## 创建物品图标（类型色块+首字+数量）
func _create_item_icon(entry: Dictionary) -> void:
	var item_id: String = entry.id
	var def: Dictionary = entry.def
	var count: int = entry.count
	var type: String = def.get("type", "")
	var name: String = def.get("name", item_id)

	# 图标容器
	var icon_btn := Button.new()
	icon_btn.custom_minimum_size = Vector2(90, 90)
	icon_btn.add_theme_font_size_override("font_size", 11)
	# 图标文字：类型首字 + 物品名首字
	var type_char: String = _type_char(type)
	var name_char: String = name.substr(0, 1)
	icon_btn.text = type_char + "\n" + name_char
	if count > 1:
		icon_btn.text += "\n×" + str(count)
	icon_btn.add_theme_color_override("font_color", _type_color(type))
	# 已装备标记
	var equipped: Dictionary = InventoryManager.get_equipped()
	if equipped.get(def.get("slot", "")) == item_id:
		icon_btn.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
		icon_btn.text = "★\n" + icon_btn.text
	# 点击展示详情
	icon_btn.pressed.connect(func(): _show_detail(entry))
	_grid_container.add_child(icon_btn)


## 显示详情
func _show_detail(entry: Dictionary) -> void:
	_current_entry = entry
	var def: Dictionary = entry.def
	var item_id: String = entry.id
	var count: int = entry.count
	var type: String = def.get("type", "")
	# 名称
	_detail_name.text = def.get("name", item_id)
	_detail_name.add_theme_color_override("font_color", _type_color(type))
	# 描述
	_detail_desc.text = def.get("description", "")
	if count > 1:
		_detail_desc.text += "\n[color=gray]数量：%d[/color]" % count
	# 属性
	var stats: Dictionary = def.get("stats", {})
	if stats.is_empty():
		_detail_stats.text = ""
	else:
		var parts: Array = []
		for stat_id in stats:
			parts.append("%s +%d" % [_stat_name(stat_id), stats[stat_id]])
		_detail_stats.text = "\n".join(parts)
	# 操作按钮
	_action_btn.visible = false
	if type == "weapon" or type == "armor":
		var slot_name: String = def.get("slot", "")
		var equipped: Dictionary = InventoryManager.get_equipped()
		if equipped.get(slot_name) == item_id:
			_action_btn.text = "卸下"
			_action_btn.visible = true
		else:
			_action_btn.text = "装备"
			_action_btn.visible = true
	elif type == "consumable":
		_action_btn.text = "使用"
		_action_btn.visible = true


## 空详情
func _show_empty_detail() -> void:
	_current_entry = {}
	_detail_name.text = "选择物品查看详情"
	_detail_name.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
	_detail_desc.text = ""
	_detail_stats.text = ""
	_action_btn.visible = false


## 操作按钮回调
func _on_action_pressed() -> void:
	if _current_entry.is_empty():
		return
	var item_id: String = _current_entry.id
	var def: Dictionary = _current_entry.def
	var type: String = def.get("type", "")
	if type == "weapon" or type == "armor":
		var slot_name: String = def.get("slot", "")
		var equipped: Dictionary = InventoryManager.get_equipped()
		if equipped.get(slot_name) == item_id:
			InventoryManager.unequip_slot(slot_name)
		else:
			InventoryManager.equip_item(item_id)
		_refresh()
		# 重新选中当前物品
		_show_detail(_current_entry)
	elif type == "consumable":
		InventoryManager.use_consumable(item_id)
		_refresh()


## 更新装备状态
func _update_equip_status() -> void:
	var equipped: Dictionary = InventoryManager.get_equipped()
	if equipped.is_empty():
		_equip_status_label.text = "装备：无"
	else:
		var parts: Array = []
		for slot in equipped:
			var item_id: String = equipped[slot]
			var def: Dictionary = InventoryManager._item_defs.get(item_id, {})
			parts.append("%s: %s" % [_slot_name(slot), def.get("name", item_id)])
		_equip_status_label.text = "装备：" + "  |  ".join(parts)


## 辅助：类型首字
func _type_char(type: String) -> String:
	match type:
		"weapon":
			return "剑"
		"armor":
			return "甲"
		"consumable":
			return "药"
		"skill_word":
			return "词"
		"key_item":
			return "钥"
		"material":
			return "材"
		_:
			return "物"


## 辅助：类型颜色
func _type_color(type: String) -> Color:
	match type:
		"weapon":
			return Color(0.95, 0.75, 0.4)
		"armor":
			return Color(0.5, 0.7, 0.9)
		"consumable":
			return Color(0.6, 0.9, 0.6)
		"skill_word":
			return Color(0.8, 0.6, 1.0)
		"key_item":
			return Color(0.95, 0.85, 0.5)
		"material":
			return Color(0.7, 0.7, 0.7)
		_:
			return Color(0.9, 0.9, 0.9)


## 辅助：类型中文名
func _type_name(type: String) -> String:
	match type:
		"weapon":
			return "武器"
		"armor":
			return "防具"
		"consumable":
			return "消耗品"
		"skill_word":
			return "技能词"
		"key_item":
			return "关键道具"
		"material":
			return "材料"
		_:
			return type


## 辅助：槽位中文名
func _slot_name(slot: String) -> String:
	match slot:
		"weapon":
			return "武器"
		"armor":
			return "防具"
		_:
			return slot


## 辅助：属性中文名
func _stat_name(stat_id: String) -> String:
	match stat_id:
		"attack_damage":
			return "攻击"
		"damage_reduction":
			return "减伤"
		"max_hp":
			return "生命"
		_:
			return stat_id
