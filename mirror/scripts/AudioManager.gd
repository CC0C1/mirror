extends Node
## 音频管理器 - 总线初始化、BGM/SFX播放接口（autoload）
## 在_ready中动态创建BGM/SFX总线（无需手动配置default_bus_layout）
## 所有play方法在stream为null时安全跳过，便于在音频文件就绪前先接入

const BUS_MASTER: String = "Master"
const BUS_BGM: String = "BGM"
const BUS_SFX: String = "SFX"

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
const SFX_POOL_SIZE: int = 8
var _sfx_pool_index: int = 0


func _ready() -> void:
	# 确保总线存在（Master默认存在，BGM/SFX动态创建）
	_ensure_bus(BUS_BGM, BUS_MASTER)
	_ensure_bus(BUS_SFX, BUS_MASTER)
	# BGM播放器（循环）
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = BUS_BGM
	add_child(_bgm_player)
	# SFX对象池（避免频繁创建/销毁）
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = BUS_SFX
		add_child(player)
		_sfx_pool.append(player)


## 确保总线存在，不存在则创建并设置发送目标
func _ensure_bus(bus_name: String, send_target: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	var target_idx: int = AudioServer.get_bus_index(send_target)
	if target_idx != -1:
		AudioServer.set_bus_send(idx, send_target)


## 播放BGM（循环），若已播放则替换
func play_bgm(stream: AudioStream) -> void:
	if stream == null:
		return
	if _bgm_player.stream == stream and _bgm_player.playing:
		return
	_bgm_player.stream = stream
	_bgm_player.play()


## 停止BGM
func stop_bgm() -> void:
	_bgm_player.stop()


## 播放SFX（从对象池取播放器，轮流复用）
func play_sfx(stream: AudioStream) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer = _sfx_pool[_sfx_pool_index]
	_sfx_pool_index = (_sfx_pool_index + 1) % SFX_POOL_SIZE
	player.stream = stream
	player.play()


## 设置总线音量（dB）
func set_bus_volume(bus_name: String, volume_db: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, volume_db)


## 获取总线音量（dB）
func get_bus_volume(bus_name: String) -> float:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		return AudioServer.get_bus_volume_db(idx)
	return 0.0


## 设置总线静音
func set_bus_mute(bus_name: String, muted: bool) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, muted)
