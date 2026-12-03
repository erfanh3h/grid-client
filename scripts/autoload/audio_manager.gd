extends Node
## Procedural audio integration hub with pooled AudioStreamPlayers.
## Provides clean sound cues for all planning and combat events without external audio dependencies.

const POOL_SIZE := 10
const SAMPLE_RATE := 22050

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _cursor: int = 0


func _ready() -> void:
	for _i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)

	_streams["select"] = _build_tone(520.0, 520.0, 0.05, 0.18)
	_streams["purchase"] = _build_tone(440.0, 660.0, 0.10, 0.22)
	_streams["place"] = _build_tone(320.0, 480.0, 0.09, 0.24)
	_streams["move"] = _build_tone(260.0, 310.0, 0.07, 0.14)
	_streams["merge"] = _build_tone(392.0, 784.0, 0.24, 0.28)
	_streams["attack"] = _build_tone(340.0, 180.0, 0.08, 0.18)
	_streams["damage"] = _build_tone(190.0, 110.0, 0.09, 0.20)
	_streams["crit"] = _build_tone(640.0, 960.0, 0.16, 0.30)
	_streams["death"] = _build_tone(220.0, 70.0, 0.24, 0.26)
	_streams["victory"] = _build_tone(523.25, 783.99, 0.35, 0.26)
	_streams["defeat"] = _build_tone(293.66, 146.83, 0.38, 0.26)


func play_cue(cue_name: String) -> void:
	if not AppConfig.audio_enabled:
		return
	if not _streams.has(cue_name):
		return
	var player := _players[_cursor]
	_cursor = (_cursor + 1) % POOL_SIZE
	player.stream = _streams[cue_name]
	player.volume_db = AppConfig.sfx_volume_db
	player.play()


func _build_tone(freq_start: float, freq_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var sample_count := maxi(1, int(float(SAMPLE_RATE) * duration))
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var phase := 0.0

	for i in sample_count:
		var t := float(i) / float(sample_count)
		var freq := lerpf(freq_start, freq_end, t)
		var env := (1.0 - t) * minf(1.0, t * 18.0)
		phase += TAU * freq / float(SAMPLE_RATE)
		var val := clampi(int(sin(phase) * env * amp * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, val)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = pcm
	return wav
