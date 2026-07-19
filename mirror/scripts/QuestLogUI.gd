extends Control
## 任务日志UI - 显示活跃任务和已完成任务
## 由 MenuHub 调用显示


func _ready() -> void:
	custom_minimum_size = Vector2(560, 400)
	_refresh()


func _refresh() -> void:
	for child in get_children():
		child.queue_free()
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	scroll.add_child(vbox)
	# 活跃任务
	var active_label := Label.new()
	active_label.text = "进行中"
	active_label.add_theme_font_size_override("font_size", 16)
	active_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	vbox.add_child(active_label)
	var quests: Array = QuestManager.get_active_quests()
	if quests.is_empty():
		var empty := Label.new()
		empty.text = "  当前没有活跃任务"
		empty.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
		vbox.add_child(empty)
	for quest in quests:
		vbox.add_child(_create_quest_box(quest))
	# 已完成任务
	var completed: Array = QuestManager._completed_quests
	if not completed.is_empty():
		var sep := HSeparator.new()
		vbox.add_child(sep)
		var done_label := Label.new()
		done_label.text = "已完成"
		done_label.add_theme_font_size_override("font_size", 16)
		done_label.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
		vbox.add_child(done_label)
		for quest_id in completed:
			var def: Dictionary = QuestManager._quests.get(quest_id, {})
			var done_box := VBoxContainer.new()
			done_box.add_theme_constant_override("separation", 2)
			var title := Label.new()
			title.text = "✓ " + def.get("title", quest_id)
			title.add_theme_font_size_override("font_size", 14)
			title.add_theme_color_override("font_color", Color(0.5, 0.7, 0.5))
			done_box.add_child(title)
			vbox.add_child(done_box)


func _create_quest_box(quest: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	var type_tag: String = "【主线】" if quest.get("type") == "main" else "【羁绊】"
	var title := Label.new()
	title.text = type_tag + quest.get("title", "")
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	box.add_child(title)
	var desc := Label.new()
	desc.text = quest.get("description", "")
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)
	for obj in quest.get("objectives", []):
		var obj_label := Label.new()
		obj_label.text = "  • %s (%d/%d)" % [obj.get("text", ""), obj.get("current", 0), obj.get("target", 1)]
		obj_label.add_theme_font_size_override("font_size", 13)
		var done: bool = obj.get("current", 0) >= obj.get("target", 1)
		obj_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.5) if done else Color(0.6, 0.65, 0.75))
		box.add_child(obj_label)
	return box
