class_name TavernMusic
extends RefCounted
## 程序合成酒馆循环 BGM：普通营业 / 节庆 / 攻城三首，全部运行时 PCM 生成，无缝循环。

const RATE := 22050
static var _streams := {}


static func get_stream(name: String) -> AudioStreamWAV:
	if _streams.is_empty():
		_build()
	return _streams.get(name, null)


static func _mix_note(buf: PackedByteArray, start_sample: int, dur_s: float, f: float, vol: float, cut := 1.0) -> void:
	var n := int(dur_s * RATE)
	for i in n:
		var idx := start_sample + i
		if idx >= buf.size():
			return
		var t := float(i) / n
		var env := minf(1.0, t * 14.0) * exp(-2.4 * t * cut)
		var ph := TAU * f * float(idx) / RATE
		var s := sin(ph) + 0.16 * sin(2.0 * ph) + 0.06 * sin(3.0 * ph)
		var add := s * env * vol
		var old := buf.decode_s16(idx * 2) / 32000.0
		buf.encode_s16(idx * 2, int(clampf(old + add, -1.0, 1.0) * 32000.0))


static func _mix_bass(buf: PackedByteArray, start_sample: int, dur_s: float, f: float, vol: float) -> void:
	var n := int(dur_s * RATE)
	for i in n:
		var idx := start_sample + i
		if idx >= buf.size():
			return
		var t := float(i) / n
		var env := minf(1.0, t * 20.0) * exp(-1.1 * t)
		var ph := TAU * f * float(idx) / RATE
		var s := sin(ph) + 0.1 * sin(2.0 * ph)
		var add := s * env * vol
		var old := buf.decode_s16(idx * 2) / 32000.0
		buf.encode_s16(idx * 2, int(clampf(old + add, -1.0, 1.0) * 32000.0))


static func _mix_thud(buf: PackedByteArray, start_sample: int, vol: float) -> void:
	var n := int(0.3 * RATE)
	for i in n:
		var idx := start_sample + i
		if idx >= buf.size():
			return
		var t := float(i) / n
		var env := exp(-9.0 * t)
		var s := sin(TAU * 62.0 * float(idx) / RATE) + (randf() * 2.0 - 1.0) * 0.25 * env
		var add := s * env * vol
		var old := buf.decode_s16(idx * 2) / 32000.0
		buf.encode_s16(idx * 2, int(clampf(old + add, -1.0, 1.0) * 32000.0))


## 琶音小调循环：chords = [[根, 三音, 五音], ...]，每和弦 chord_s 秒，8 分音符琶音
static func _build_arp_loop(chords: Array, chord_s: float, vol: float, with_ticks := false) -> AudioStreamWAV:
	var total_s := chord_s * chords.size()
	var buf := PackedByteArray()
	buf.resize(int(total_s * RATE) * 2)
	buf.fill(0)
	var step := 0.25  ## 8 分音符
	var ci := 0
	for chord in chords:
		var base := int(ci * chord_s * RATE)
		var root: float = chord[0]
		_mix_bass(buf, base, chord_s, root * 0.5, vol * 0.8)
		var pattern: Array = [chord[0], chord[1], chord[2], chord[1], chord[0], chord[1], chord[2], chord[1]]
		for k in pattern.size():
			_mix_note(buf, base + int(k * step * RATE), step * 1.15, pattern[k], vol)
		if with_ticks:
			_mix_thud(buf, base + int(chord_s * RATE * 0.5), vol * 0.25)
		ci += 1
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = buf
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = buf.size() / 2
	return wav


static func _build_siege_loop() -> AudioStreamWAV:
	var total_s := 8.0
	var buf := PackedByteArray()
	buf.resize(int(total_s * RATE) * 2)
	buf.fill(0)
	var n := buf.size() / 2
	for i in n:
		var t := float(i) / RATE
		var trem := 0.75 + 0.25 * sin(TAU * 0.6 * t)
		var s := sin(TAU * 73.42 * t) * 0.5 + sin(TAU * 110.0 * t) * 0.25 + sin(TAU * 146.83 * t + 0.7) * 0.12
		buf.encode_s16(i * 2, int(clampf(s * trem * 0.5, -1.0, 1.0) * 32000.0))
	_mix_thud(buf, 0, 0.5)
	_mix_thud(buf, int(3.4 * RATE), 0.4)
	_mix_thud(buf, int(6.2 * RATE), 0.45)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = buf
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = buf.size() / 2
	return wav


static func _build() -> void:
	# 营业曲：Am-F-C-G 琶音，温暖慢速
	_streams["tavern"] = _build_arp_loop([
		[220.0, 261.63, 329.63],
		[174.61, 220.0, 261.63],
		[130.81, 164.81, 196.0],
		[196.0, 246.94, 293.66],
	], 2.0, 0.22)
	# 节庆曲：C-G-Am-F，快一点，带铃鼓点
	_streams["festival"] = _build_arp_loop([
		[261.63, 329.63, 392.0],
		[196.0, 246.94, 293.66],
		[220.0, 261.63, 329.63],
		[174.61, 220.0, 261.63],
	], 1.6, 0.26, true)
	# 攻城曲：低音持续音 + 远处鼓点
	_streams["siege"] = _build_siege_loop()
