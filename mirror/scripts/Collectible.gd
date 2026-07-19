extends Area2D
## 可拾取物 - 词碎片/药剂（运行时动态创建）

enum Type { WORD_SHARD, FLASK }

var type: int = Type.WORD_SHARD

var _body: ColorRect


func _ready() -> void:
	# 自建视觉
	_body = ColorRect.new()
	_body.position = Vector2(-7, -7)
	_body.size = Vector2(14, 14)
	match type:
		Type.WORD_SHARD:
			_body.color = Color(0.5, 0.85, 1.0)
		Type.FLASK:
			_body.color = Color(0.4, 1.0, 0.4)
	add_child(_body)
	# 碰撞
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 20)
	col.shape = rect
	add_child(col)
	# 拾取检测
	body_entered.connect(_on_body_entered)
	# 淡入
	modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 1.0, 0.2)
	# 漂浮动画
	var float_tween := create_tween().set_loops()
	float_tween.tween_property(_body, "position:y", -4.0, 0.7).as_relative()
	float_tween.tween_property(_body, "position:y", 4.0, 0.7).as_relative()


func _on_body_entered(body: Node2D) -> void:
	if body == GameManager.player_node:
		_collect()


func _collect() -> void:
	var player := GameManager.player_node
	if player:
		match type:
			Type.WORD_SHARD:
				player.pickup_word_shard()
			Type.FLASK:
				player.add_flask(1)
	# 推进采集类任务目标
	QuestManager.progress_by_objective_id("collect_item", 1)
	_spawn_pickup_feedback()
	queue_free()


func _spawn_pickup_feedback() -> void:
	var label := Label.new()
	label.text = "+词" if type == Type.WORD_SHARD else "+药"
	label.position = global_position + Vector2(0, -20)
	label.z_index = 100
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.5, 0.9, 1.0) if type == Type.WORD_SHARD else Color(0.4, 1.0, 0.4))
	get_tree().current_scene.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 30, 0.5)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(label.queue_free)
