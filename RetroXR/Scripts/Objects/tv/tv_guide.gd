## Channel directory drawn into the set's OSD texture.
extends Control

const PAGE_SIZE := 8
const CYAN := Color("58f3ff")
const NAVY := Color("061438")
const SOURCES := {"hdhomerun": "HDHR", "m3u": "IPTV", "jellyfin": "Jellyfin"}

var selected := 0
var _station := ""
var _channels: Array[Dictionary] = []


func refresh(channels: Array[Dictionary], current := -1) -> void:
	_channels = channels
	if current >= 0:
		selected = current
	elif not _station.is_empty():
		# Discovery can insert stations before the highlighted one.
		for i in channels.size():
			if channels[i].get("url", "") == _station:
				selected = i
				break
	move_by(0)


func move_by(delta: int) -> void:
	selected = clampi(selected + delta, 0, maxi(0, _channels.size() - 1))
	_station = "" if _channels.is_empty() else str(_channels[selected].get("url", ""))
	queue_redraw()


func _draw() -> void:
	# The set's OSD is 512 x 366. Leave a safe margin around the curved edges.
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(512, 366))
	draw_rect(Rect2(0, 0, 512, 366), NAVY)
	_text("CHANNEL GUIDE", 32, 44, 315, 25, CYAN)
	var start := selected - selected % PAGE_SIZE
	if _channels.is_empty():
		_text("No channels available", 32, 180, 445, 21, Color.WHITE)
	else:
		_text("%d / %d" % [selected + 1, _channels.size()], 350, 44, 130, 18, CYAN, true)
	for i in range(start, mini(start + PAGE_SIZE, _channels.size())):
		var y := 79 + (i - start) * 31
		var channel := _channels[i]
		var ink := NAVY if i == selected else Color.WHITE
		if i == selected:
			draw_rect(Rect2(24, y - 22, 464, 30), CYAN)
		_text(str(channel.get("number", "")), 32, y, 72, 18, ink)
		_text(str(channel.get("name", "")), 110, y, 283, 19, ink)
		_text(SOURCES.get(channel.get("source", ""), "TV"), 398, y, 82, 16, ink, true)
	_text("↑↓ Select    ←→ Page    OK Tune    MENU Exit", 32, 333, 450, 17, CYAN)


func _text(value: String, x: int, y: int, width: int, pixels: int, ink: Color, right := false) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), value,
		HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, width, pixels, ink)
