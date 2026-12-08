extends Node
## 统一开源音效与环境背景音乐管理器（支持无头测试静音安全模式）

var _bgm_player: AudioStreamPlayer = null
var _current_bgm: String = ""
var _sfx_cache: Dictionary = {}
var muted: bool = false


func _ready() -> void:
	if DisplayServer.get_name().contains("headless"):
		muted = true
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -9.0
	add_child(_bgm_player)


func play_bgm(track_name: String, vol_db: float = -9.0) -> void:
	if muted or _current_bgm == track_name:
		return
	var path: String = "res://assets/audio/%s.wav" % track_name
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	_current_bgm = track_name
	_bgm_player.stream = stream
	_bgm_player.volume_db = vol_db
	_bgm_player.play()
	if not _bgm_player.finished.is_connected(_on_bgm_finished):
		_bgm_player.finished.connect(_on_bgm_finished)


func _on_bgm_finished() -> void:
	if not muted and _bgm_player.stream != null:
		_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm = ""
	if _bgm_player != null:
		_bgm_player.stop()


func play_sfx(sfx_name: String, vol_db: float = -4.0, pitch_jitter: float = 0.08) -> void:
	if muted:
		return
	var stream: AudioStream = null
	if _sfx_cache.has(sfx_name):
		stream = _sfx_cache[sfx_name]
	else:
		for ext in ["wav", "ogg"]:
			var p: String = "res://assets/audio/%s.%s" % [sfx_name, ext]
			if ResourceLoader.exists(p):
				stream = load(p) as AudioStream
				break
		if stream != null:
			_sfx_cache[sfx_name] = stream
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = vol_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
