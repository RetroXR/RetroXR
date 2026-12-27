extends Node
## http_wait_probe -- threaded HTTPRequests against a local server, DevTools/net/http_wait_server.py
## (127.0.0.1:18765 plain, :18766 TLS, :18767 which accepts and never speaks).
##   --mode=cancel  cancel / free / time out requests at random moments; prints how
##                  long the main thread was held. A freeze shows as no RESULT line.
##   --mode=data    bodies of every shape, checked by SHA-256
##   --mode=url     --burst requests to --url=, --at_once= of them at a time: wall time
##   --mode=audio   a game runs while --burst requests wait at once; prints the
##                  mixer's underruns in quiet and busy seconds (--root= --rom= --core=)

const PLAIN := "http://127.0.0.1:18765"
const TLS := "https://127.0.0.1:18766"
const MUTE := "127.0.0.1:18767"

var _args := {}
var _rng := RandomNumberGenerator.new()
var _worst_frame := 0
var _last := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_rng.seed = int(_args.get("seed", "1"))
	await get_tree().create_timer(2.0).timeout
	print("[probe] engine %s" % Engine.get_version_info()["hash"])
	match str(_args.get("mode", "")):
		"cancel": await _cancel()
		"data": await _data()
		"audio": await _audio()
		"url": await _url()
	get_tree().quit(0)


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if _last > 0:
		_worst_frame = maxi(_worst_frame, now - _last)
	_last = now


func _new_request() -> HTTPRequest:
	var http := HTTPRequest.new()
	http.use_threads = true
	if not _args.has("verify"):
		http.set_tls_options(TLSOptions.client_unsafe())
	add_child(http)
	return http


func _cancel() -> void:
	var urls := [PLAIN + "/silent", TLS + "/silent", "http://" + MUTE + "/x", "https://" + MUTE + "/x",
		PLAIN + "/half?3000000", TLS + "/half?3000000", PLAIN + "/redirsilent", TLS + "/redirsilent",
		PLAIN + "/drip?200000", TLS + "/drip?200000", PLAIN + "/len?3000000", TLS + "/len?3000000"]
	var n := int(_args.get("n", "600"))
	var worst := {"cancel": 0, "free": 0, "timeout": 0}
	var count := {"cancel": 0, "free": 0, "timeout": 0}
	var reused_bad := 0
	for i: int in n:
		var url: String = urls[i % urls.size()]
		var how: String = ["cancel", "free", "timeout"][(i / urls.size()) % 3]
		var http := _new_request()
		var got := [-1]
		http.request_completed.connect(func(r: int, _c: int, _h: PackedStringArray, _b: PackedByteArray) -> void: got[0] = r)
		var delay := _rng.randf_range(0.0, 0.06) if i % 5 else 0.0
		if how == "timeout":
			http.timeout = maxf(delay, 0.001)
		http.request(url)
		printerr("[probe] %d %s %s after %.1f ms" % [i, how, url, delay * 1000.0])
		if how == "timeout":
			_worst_frame = 0
			while got[0] < 0:
				await get_tree().process_frame
			await get_tree().process_frame
			worst[how] = maxi(worst[how], _worst_frame)
			http.queue_free()
		else:
			var until := Time.get_ticks_usec() + int(delay * 1e6)
			while Time.get_ticks_usec() < until:
				await get_tree().process_frame
			var t := Time.get_ticks_usec()
			if how == "cancel":
				http.cancel_request()
			else:
				http.free()
			worst[how] = maxi(worst[how], Time.get_ticks_usec() - t)
			if how == "cancel":
				# The same node must still be able to fetch.
				got[0] = -1
				http.request(PLAIN + "/len?5000")
				while got[0] < 0:
					await get_tree().process_frame
				if got[0] != HTTPRequest.RESULT_SUCCESS:
					reused_bad += 1
				http.queue_free()
		count[how] += 1
	print("[probe] RESULT %s, main thread held at worst (ms): cancel %.1f free %.1f timeout frame %.1f; reuse failures %d" % [
		count, worst["cancel"] / 1000.0, worst["free"] / 1000.0, worst["timeout"] / 1000.0, reused_bad])


func _fetch(url: String, post := PackedByteArray()) -> Array:
	var http := _new_request()
	if post.is_empty():
		http.request(url)
	else:
		http.request_raw(url, PackedStringArray(), HTTPClient.METHOD_POST, post)
	var r: Array = await http.request_completed
	http.queue_free()
	return r


func _data() -> void:
	var bad := 0
	for base: String in [PLAIN, TLS]:
		for path: String in ["/len?0", "/len?1", "/len?70000", "/len?30000000", "/close?0", "/close?1", "/close?4000000",
				"/chunked?1", "/chunked?4000000", "/gzip?4000000", "/drip?100000", "/redir?70000", "/err?5000", "/drop?100000", "/slow?300"]:
			var t := Time.get_ticks_msec()
			var r: Array = await _fetch(base + path)
			var sha := ""
			for h: String in r[2]:
				if h.begins_with("X-Sha: "):
					sha = h.trim_prefix("X-Sha: ")
			var same := "-" if sha.is_empty() else str(_sha(r[3]) == sha)
			if same == "false" and not path.begins_with("/drop"):
				bad += 1
			print("[probe] DATA %s%s result %d code %d bytes %d sha_ok %s | %d ms" % [
				base.get_slice(":", 0), path, r[0], r[1], (r[3] as PackedByteArray).size(), same, Time.get_ticks_msec() - t])
		var up := PackedByteArray()
		up.resize(3000000)
		for k: int in range(0, up.size(), 997):
			up[k] = k & 255
		var pr: Array = await _fetch(base + "/post", up)
		var ok: bool = (pr[3] as PackedByteArray).get_string_from_ascii() == _sha(up)
		bad += 0 if ok else 1
		print("[probe] DATA %s/post result %d code %d upload_ok %s" % [base.get_slice(":", 0), pr[0], pr[1], ok])
	print("[probe] RESULT %d bad" % bad)


func _sha(b: PackedByteArray) -> String:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	if not b.is_empty():
		c.update(b)
	return c.finish().hex_encode()


func _audio() -> void:
	AudioServer.set_bus_mute(0, true)
	var mx: Object = Engine.get_singleton("MetaXRAudio")
	mx.call("set_enabled", true)
	var obj: Object = ClassDB.instantiate("Libretro")
	var lib := obj as Node
	add_child(lib)
	lib.call("StartContent", _args["root"], _args["core"], _args["rom"])
	var ids := PackedInt32Array()
	while ids.is_empty():
		await get_tree().process_frame
		ids = lib.call("GetAudioVoiceIds")
	for id: int in ids:
		mx.call("set_voice_pose", id, Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3.UP)
		mx.call("set_voice_gain", id, 1.0)
	await get_tree().create_timer(6.0).timeout
	var burst := int(_args.get("burst", "27"))
	var at_once := int(_args.get("at_once", str(burst)))
	var totals := {"quiet": 0, "busy": 0}
	for round_i: int in int(_args.get("rounds", "8")):
		for leg: String in ["quiet", "busy"]:
			mx.call("reset_underrun_count")
			_worst_frame = 0
			var low := 1 << 30
			var f0 := int(lib.call("GetFrameCount"))
			var t0 := Time.get_ticks_msec()
			print("[probe] MARK %s %d" % [leg, int(Time.get_unix_time_from_system() * 1000.0)])
			var state := {"left": burst, "started": 0}
			if leg == "busy":
				for k: int in at_once:
					_next(state, burst)
			while Time.get_ticks_msec() - t0 < 1500 or (leg == "busy" and int(state["left"]) > 0):
				await get_tree().process_frame
				low = mini(low, int(mx.call("voice_frames_available", ids[0])))
			var span := Time.get_ticks_msec() - t0
			var under := int(mx.call("get_underrun_count"))
			totals[leg] += under
			print("[probe] MARK end %d" % int(Time.get_unix_time_from_system() * 1000.0))
			print("[probe] %s %d: underruns %d, lowest queue %.1f ms, game %.1f fps, longest frame %.1f ms, %d ms" % [
				leg, round_i, under, 1000.0 * low / AudioServer.get_mix_rate(),
				1000.0 * (int(lib.call("GetFrameCount")) - f0) / span, _worst_frame / 1000.0, span])
			await get_tree().create_timer(0.3).timeout
	print("[probe] RESULT underruns quiet %d busy %d (target queue %.1f ms)" % [
		totals["quiet"], totals["busy"], float(mx.call("get_target_latency_ms"))])
	lib.call("StopContent")
	await get_tree().create_timer(1.0).timeout


func _next(state: Dictionary, burst: int) -> void:
	if int(state["started"]) >= burst:
		return
	state["started"] += 1
	var http := _new_request()
	http.request_completed.connect(func(_r: int, _c: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		http.queue_free()
		state["left"] -= 1
		_next(state, burst))
	http.request(str(_args.get("url", TLS + "/slow?%d" % int(_args.get("wait", "400")))))


func _url() -> void:
	var burst := int(_args.get("burst", "27"))
	for round_i: int in int(_args.get("rounds", "3")):
		var state := {"left": burst, "started": 0}
		_worst_frame = 0
		var t := Time.get_ticks_msec()
		print("[probe] MARK busy 0")
		for k: int in int(_args.get("at_once", str(burst))):
			_next(state, burst)
		while int(state["left"]) > 0:
			await get_tree().process_frame
		print("[probe] MARK end 0")
		print("[probe] RESULT round %d: %d ms, longest frame %.1f ms" % [round_i, Time.get_ticks_msec() - t, _worst_frame / 1000.0])
		await get_tree().create_timer(1.0).timeout
