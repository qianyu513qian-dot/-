class_name SFX
extends RefCounted
## 程序合成音效：无需音频素材，运行时用 PCM 生成。get_stream(name) 惰性构建并缓存。

const RATE := 22050
static var _streams := {}


static func get_stream(name: String) -> AudioStreamWAV:
	if _streams.is_empty():
		_build()
	return _streams[name]


static func _tone(dur: float, f0: float, f1: float, vol: float, decay: float, noise_vol := 0.0) -> PackedByteArray:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var nphase := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t)
		phase += TAU * f / RATE
		nphase += TAU * 500.0 / RATE
		var env := exp(-decay * t)
		var s := sin(phase) + 0.3 * sin(2.0 * phase)
		if noise_vol > 0.0:
			s += (randf() * 2.0 - 1.0) * noise_vol * (1.0 - t * 0.5)
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	return data


static func _join(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray(a)
	out.append_array(b)
	return out


static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


static func _build() -> void:
	_streams["coin"] = _wav(_tone(0.22, 950.0, 1500.0, 0.5, 8.0))
	_streams["good"] = _wav(_join(_tone(0.12, 660.0, 660.0, 0.4, 3.0), _tone(0.24, 880.0, 880.0, 0.45, 5.0)))
	_streams["bad"] = _wav(_tone(0.34, 230.0, 150.0, 0.5, 6.0))
	_streams["serve"] = _wav(_tone(0.3, 300.0, 260.0, 0.35, 7.0, 0.5))
	_streams["click"] = _wav(_tone(0.06, 1200.0, 900.0, 0.3, 16.0))
	_streams["day"] = _wav(_join(_tone(0.14, 523.0, 523.0, 0.4, 3.0), _tone(0.3, 784.0, 784.0, 0.45, 4.0)))
	# 工位过程音：秤摆 / 火焰 / 倒酒 / 翻面
	_streams["scale"] = _wav(_join(_tone(0.08, 1400.0, 1100.0, 0.3, 10.0), _tone(0.12, 900.0, 700.0, 0.3, 8.0)))
	_streams["flame"] = _wav(_tone(0.5, 320.0, 180.0, 0.35, 4.0, 0.85))
	_streams["pour"] = _wav(_tone(0.55, 500.0, 700.0, 0.28, 1.5, 0.6))
	_streams["flip"] = _wav(_tone(0.14, 400.0, 650.0, 0.4, 9.0, 0.45))
