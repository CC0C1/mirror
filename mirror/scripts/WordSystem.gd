extends Node
## 词系统 - 管理词数据和标签系统（autoload）

# 词数据字典：id -> 词数据
var _words: Dictionary = {}
# 方向数据字典：direction_id -> {name, opposite}
var _directions: Dictionary = {}
# 标签索引：tag -> [word_id, ...]
var _tag_index: Dictionary = {}


func _ready() -> void:
	_load_data()


## 从 JSON 加载所有词数据
func _load_data() -> void:
	var file := FileAccess.open("res://data/words.json", FileAccess.READ)
	if file == null:
		push_error("WordSystem: 无法加载 data/words.json")
		return
	var json_text := file.get_as_text()
	file.close()
	var data = JSON.parse_string(json_text)
	if data == null:
		push_error("WordSystem: words.json 解析失败")
		return
	# 加载方向定义
	for dir_id in data["directions"]:
		_directions[dir_id] = data["directions"][dir_id]
	# 加载词定义并建立标签索引
	for word in data["words"]:
		_words[word["id"]] = word
		for tag in word.get("tags", []):
			if not _tag_index.has(tag):
				_tag_index[tag] = []
			_tag_index[tag].append(word["id"])


## 获取单个词数据
func get_word(word_id: String) -> Dictionary:
	return _words.get(word_id, {})


## 获取全部词
func get_all_words() -> Array:
	return _words.values()


## 获取方向定义
func get_direction(dir_id: String) -> Dictionary:
	return _directions.get(dir_id, {})


## 获取方向的对立方向
func get_opposite(dir_id: String) -> String:
	var dir: Dictionary = _directions.get(dir_id, {})
	return dir.get("opposite", "")


## 按标签查找词
func get_words_by_tag(tag: String) -> Array:
	var result: Array = []
	for word_id in _tag_index.get(tag, []):
		result.append(_words[word_id])
	return result


## 获取所有标签
func get_all_tags() -> Array:
	return _tag_index.keys()
