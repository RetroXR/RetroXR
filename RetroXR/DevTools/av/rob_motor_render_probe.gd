## R.O.B.'s motor and spinner sounds as the game plays them, rendered to a WAV to
## listen to: a real robot (and Gyro Set) runs the reference video's pick-and-place
## at the game's own speeds, and every PcmLoopVoice's render() is mixed per physics
## tick instead of being pushed to a device. Headless is fine (nothing is drawn).
##
##   "$godot" --headless --path RetroXR res://DevTools/av/rob_motor_render_probe.tscn [-- --out=<file.wav>]
##
## Prints each clip change ("[robsnd] t=... turn: start -> loop") and writes the mix
## (default build_out/rob_motor_ingame.wav, gitignored).
extends Node3D

const ROB_SCENE := preload("res://Scenes/Objects/peripherals/rob/nes_rob.tscn")

var _out := "res://../build_out/rob_motor_ingame.wav"
var _mix := PackedVector2Array()
var _voices: Array[PcmLoopVoice] = []
var _tags: Dictionary = {}
var _rate := 48000.0
var _t := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	get_tree().create_timer(180.0, true, false, true).timeout.connect(func() -> void:
		print("[robsnd] TIMED OUT")
		get_tree().quit(1))
	AppPrefs.power_simulation = false
	_rate = AudioServer.get_mix_rate()
	var rob := ROB_SCENE.instantiate() as NesRob
	add_child(rob)
	rob.freeze = true
	var pieces := RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var spinner: RobGyroSpinner = null
	for p: RobPiece in pieces:
		if p is RobGyroSpinner:
			spinner = p
	for i in 600:
		await get_tree().physics_frame
		if RobMotorSounds.banks_ready() and spinner.spinner_sound() != null:
			break
	await _wait(30)  # the spinner's three takes land too
	for n: Node in find_children("*", "PcmLoopVoice", true, false):
		var v := n as PcmLoopVoice
		v.set_process(false)  # this probe renders them itself
		_voices.append(v)
	print("[robsnd] %d voices, mix rate %d" % [_voices.size(), int(_rate)])
	get_tree().physics_frame.connect(_render_tick)
	rob.switch_slider().set_value(1.0)
	await _idle(rob)
	await _run(rob, [RobDecoder.RIGHT])
	await _run(rob, [RobDecoder.RIGHT])
	await _run(rob, [RobDecoder.DOWN2])
	await _run(rob, [RobDecoder.DOWN2])
	await _run(rob, [RobDecoder.CLOSE])
	await _run(rob, [RobDecoder.UP2])
	await _run(rob, [RobDecoder.UP2])
	await _run(rob, [RobDecoder.LEFT, RobDecoder.LEFT, RobDecoder.LEFT])   # queued: one engagement
	await _run(rob, [RobDecoder.DOWN1])
	await _run(rob, [RobDecoder.OPEN])
	print("[robsnd] t=%.2f spinner on (holding: %s)" % [_t, rob.held_piece()])
	spinner.switch_slider().set_value(1.0)
	await _wait(240)
	spinner.switch_slider().set_value(0.0)
	await _wait(60)
	spinner.switch_slider().set_value(1.0)  # back on part way down
	await _wait(720)
	spinner.switch_slider().set_value(0.0)
	await _wait(900)
	get_tree().physics_frame.disconnect(_render_tick)
	_write()
	get_tree().quit(0)


func _render_tick() -> void:
	var n := int(round((_t + 1.0 / Engine.physics_ticks_per_second) * _rate)) - _mix.size()
	_t += 1.0 / Engine.physics_ticks_per_second
	var block := PackedVector2Array()
	block.resize(n)
	for v in _voices:
		var tag := v.tag()
		var name_ := String(v.name).trim_suffix("Voice")
		if _tags.get(name_, "") != tag:
			print("[robsnd] t=%.3f %s: %s -> %s" % [_t, name_, _tags.get(name_, ""), tag if tag != "" else "(silence)"])
			_tags[name_] = tag
		var r := v.render(n)
		var g := v.volume
		for i in n:
			block[i] += r[i] * g
	_mix.append_array(block)


func _run(rob: NesRob, cmds: Array) -> void:
	for c: int in cmds:
		rob.drive.command(c)
	await _idle(rob)
	await _wait(30)  # the real robot's pause before the next command


func _idle(rob: NesRob) -> void:
	for i in 3000:
		await get_tree().physics_frame
		if rob.drive.is_idle():
			return


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _write() -> void:
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	var peak := 0.0
	var pcm := PackedByteArray()
	pcm.resize(_mix.size() * 4)
	for i in _mix.size():
		peak = maxf(peak, maxf(absf(_mix[i].x), absf(_mix[i].y)))
		pcm.encode_s16(i * 4, clampi(int(_mix[i].x * 32767.0), -32768, 32767))
		pcm.encode_s16(i * 4 + 2, clampi(int(_mix[i].y * 32767.0), -32768, 32767))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("[robsnd] cannot write %s" % path)
		return
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + pcm.size())
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(2)
	f.store_32(int(_rate))
	f.store_32(int(_rate) * 4)
	f.store_16(4)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(pcm.size())
	f.store_buffer(pcm)
	f.close()
	print("[robsnd] wrote %s: %.1f s, peak %.3f (%.1f dBFS)" % [path, _mix.size() / _rate, peak, linear_to_db(maxf(peak, 1e-6))])
