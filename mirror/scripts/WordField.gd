extends Node
## 词场管理器 - 管理词配置和属性计算（autoload）
## 数值计算参考 POE 四维度模型：
##   最终值 = (基础值 + Σ flat) × (1 + Σ increased%) × ∏(1 + more%) × ∏(1 - less%)

signal words_changed()
signal stats_recalculated(new_stats: Dictionary)

# 词场最大容量
const MAX_WORDS: int = 8

# 玩家基础属性
const BASE_STATS: Dictionary = {
	"max_hp": 100.0,
	"movement_speed": 200.0,
	"attack_damage": 20.0,
	"attack_speed": 1.0,
	"crit_chance": 5.0,
	"crit_damage": 150.0,
	"damage_reduction": 0.0,
	"hp_regen": 0.0,
	"drop_rate": 100.0,
	"enemy_speed": 100.0,
	"boss_info": 0.0,
}

# 当前配置的词ID列表
var _word_ids: Array[String] = []
# 当前计算出的属性
var _current_stats: Dictionary = {}


func _ready() -> void:
	_current_stats = BASE_STATS.duplicate(true)
	stats_recalculated.emit(_current_stats)


## 添加词到词场
func add_word(word_id: String) -> bool:
	if _word_ids.has(word_id):
		return false
	if _word_ids.size() >= MAX_WORDS:
		return false
	_word_ids.append(word_id)
	_recalculate()
	words_changed.emit()
	return true


## 从词场移除词
func remove_word(word_id: String) -> bool:
	if not _word_ids.has(word_id):
		return false
	_word_ids.erase(word_id)
	_recalculate()
	words_changed.emit()
	return true


## 重置词场（重启时调用）
func reset_field() -> void:
	_word_ids.clear()
	_current_stats = BASE_STATS.duplicate(true)


## 存档：导出当前词场状态
func get_save_data() -> Dictionary:
	return {"word_ids": _word_ids.duplicate()}


## 读档：还原词场状态
func load_save_data(d: Dictionary) -> void:
	reset_field()
	for word_id in d.get("word_ids", []):
		add_word(word_id)


## 获取当前词场中的词ID列表
func get_word_ids() -> Array[String]:
	return _word_ids.duplicate()


## 获取当前词场中的词数据列表
func get_words() -> Array:
	var result: Array = []
	for word_id in _word_ids:
		var word := WordSystem.get_word(word_id)
		if not word.is_empty():
			result.append(word)
	return result


## 获取当前计算出的属性
func get_stats() -> Dictionary:
	return _current_stats.duplicate(true)


## 重新计算所有属性（POE 四维度模型）
func _recalculate() -> void:
	var stats := BASE_STATS.duplicate(true)
	# 按 stat_id 分组收集修饰词
	var flat_additions: Dictionary = {}   # stat_id -> 累加值
	var increased_sum: Dictionary = {}     # stat_id -> 累加百分比
	var more_multipliers: Dictionary = {}  # stat_id -> [乘数列表]
	var less_multipliers: Dictionary = {}  # stat_id -> [乘数列表]
	# 遍历词场中所有词
	for word_id in _word_ids:
		var word := WordSystem.get_word(word_id)
		if word.is_empty():
			continue
		for stat in word.get("stats", []):
			var sid: String = stat["stat_id"]
			var stype: String = stat["type"]
			var sval: float = float(stat["value"])
			match stype:
				"flat":
					flat_additions[sid] = flat_additions.get(sid, 0.0) + sval
				"increased":
					increased_sum[sid] = increased_sum.get(sid, 0.0) + sval
				"more":
					if not more_multipliers.has(sid):
						more_multipliers[sid] = []
					more_multipliers[sid].append(sval)
				"less":
					if not less_multipliers.has(sid):
						less_multipliers[sid] = []
					less_multipliers[sid].append(sval)
	# 对每个属性应用四维度计算
	for sid in stats:
		var base_val: float = stats[sid]
		var flat_val: float = flat_additions.get(sid, 0.0)
		var inc_val: float = increased_sum.get(sid, 0.0)
		# 第一步：基础值 + flat
		var result: float = base_val + flat_val
		# 第二步：× (1 + increased%)
		result *= (1.0 + inc_val / 100.0)
		# 第三步：× ∏(1 + more%)
		for mval in more_multipliers.get(sid, []):
			result *= (1.0 + mval / 100.0)
		# 第四步：× ∏(1 - less%)
		for lval in less_multipliers.get(sid, []):
			result *= (1.0 - lval / 100.0)
		stats[sid] = result
	_current_stats = stats
	stats_recalculated.emit(_current_stats)
