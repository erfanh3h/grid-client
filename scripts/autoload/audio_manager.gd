extends Node
## Procedural audio integration hub with pooled AudioStreamPlayers.
## Generates crisp multi-harmonic tactical UI & archetype combat sound cues without external dependencies.

const POOL_SIZE := 12
const SAMPLE_RATE := 22050

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _cursor: int = 0


func _ready() -> void:
	for _i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)

	_streams["select"] = _build_chord([587.33, 880.0], 0.055, 0.16)
	_streams["purchase"] = _build_tone(440.0, 660.0, 0.11, 0.22, true)
	_streams["place"] = _build_tone(240.0, 420.0, 0.09, 0.24, true)
	_streams["move"] = _build_tone(260.0, 320.0, 0.07, 0.14, false)
	_streams["merge"] = _build_chord([523.25, 659.25, 783.99, 1046.5], 0.28, 0.26)
	_streams["attack"] = _build_tone(340.0, 170.0, 0.08, 0.18, true)
	_streams["attack_guardian"] = _build_impact(180.0, 75.0, 0.12, 0.26)
	_streams["attack_runner"] = _build_tone(820.0, 340.0, 0.06, 0.18, true)
	_streams["attack_ranger"] = _build_tone(920.0, 480.0, 0.07, 0.17, false)
	_streams["attack_artillery"] = _build_impact(145.0, 48.0, 0.22, 0.30)
	_streams["attack_relay"] = _build_chord([659.25, 987.77], 0.14, 0.18)
	_streams["attack_disruptor"] = _build_tone(540.0, 290.0, 0.12, 0.20, true)
	_streams["damage"] = _build_impact(210.0, 95.0, 0.09, 0.19)
	_streams["crit"] = _build_chord([660.0, 990.0, 1320.0], 0.17, 0.26)
	_streams["death"] = _build_impact(240.0, 60.0, 0.25, 0.25)
	_streams["victory"] = _build_chord([523.25, 659.25, 783.99, 1046.5], 0.42, 0.26)
	_streams["defeat"] = _build_chord([293.66, 261.63, 196.0], 0.44, 0.24)


func play_cue(cue_name: String) -> void:
	if not AppConfig.audio_enabled:
		return
	var key := cue_name if _streams.has(cue_name) else ("attack" if cue_name.begins_with("attack") else "")
	if key.is_empty():
		return
	var player := _players[_cursor]
	_cursor = (_cursor + 1) % POOL_SIZE
	player.stream = _streams[key]
	player.volume_db = AppConfig.sfx_volume_db
	player.play()


func _build_tone(freq_start: float, freq_end: float, duration: float, amp: float, harmonic: bool) -> AudioStreamWAV:
	var sample_count := maxi(1, int(float(SAMPLE_RATE) * duration))
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var phase := 0.0
	for i in sample_count:
		var t := float(i) / float(sample_count)
		var freq := lerpf(freq_start, freq_end, t)
		var env := (1.0 - t) * minf(1.0, t * 20.0)
		phase += TAU * freq / float(SAMPLE_RATE)
		var sig := sin(phase)
		if harmonic:
			sig = sig * 0.72 + sin(phase * 2.0) * 0.28
		var val := clampi(int(sig * env * amp * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, val)
	return _pack_wav(pcm)


func _build_impact(freq_start: float, freq_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var sample_count := maxi(1, int(float(SAMPLE_RATE) * duration))
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in sample_count:
		var t := float(i) / float(sample_count)
		var freq := lerpf(freq_start, freq_end, pow(t, 0.6))
		var env := pow(1.0 - t, 1.5) * minf(1.0, t * 30.0)
		phase += TAU * freq / float(SAMPLE_RATE)
		var noise := rng.randf_range(-0.35, 0.35) * maxf(0.0, 1.0 - t * 3.5)
		var sig := sin(phase) * 0.75 + noise
		var val := clampi(int(sig * env * amp * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, val)
	return _pack_wav(pcm)


func _build_chord(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var sample_count := maxi(1, int(float(SAMPLE_RATE) * duration))
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var count := maxf(1.0, float(freqs.size()))
	for i in sample_count:
		var t := float(i) / float(sample_count)
		var env := (1.0 - t) * minf(1.0, t * 24.0)
		var sum := 0.0
		for f_idx in freqs.size():
			var f := float(freqs[f_idx])
			var stagger := maxf(0.0, t - float(f_idx) * 0.06)
			if stagger > 0.0 or f_idx == 0:
				sum += sin(TAU * f * (float(i) / float(SAMPLE_RATE)))
		var val := clampi(int((sum / count) * env * amp * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, val)
	return _pack_wav(pcm)


func _pack_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = pcm
	return wav
