## PcDiskImagesDialog — Options > Storage > "PC disk images": every image in the disks folder, which disk of the room holds it, and a
## trash button on each, asked twice (the ROM list's: the first tap turns the can into a warning, the second within three seconds removes the
## file). An image no disk holds is the one left by a disk taken out of the room, or copied in from another installation; it can be given
## to a disk from that disk's own menu (PcPart.associate_image).
##
## A panel over the whole page, like the QR scan: the menu lives in a viewport, so a native dialog is no use in a headset.
class_name PcDiskImagesDialog
extends PanelContainer

signal closed

## Two taps within this long remove an image.
const CONFIRM_SEC := 3.0
## A second tap in the same instant is the viewport's double click, not a decision.
const MIN_GAP_MSEC := 250

var disks_dir_override := ""
var _list: VBoxContainer = null
var _armed := ""
var _armed_at := 0
var _armed_btn: Button = null
var _serial := 0


## `watch` is the page this belongs to: the dialog is parented over the whole panel, so a tab switch would leave it on screen.
static func create(watch: Control = null) -> PcDiskImagesDialog:
	var d := PcDiskImagesDialog.new()
	d._watch = watch
	d._build()
	return d


var _watch: Control = null


func _on_watch_visibility_changed() -> void:
	if is_instance_valid(_watch) and not _watch.visible:
		close()


func _disks_dir() -> String:
	return disks_dir_override if not disks_dir_override.is_empty() else PcDisks.disks_root()


func _build() -> void:
	name = "PcDiskImagesDialog"
	add_theme_stylebox_override("panel", MenuStyle.rounded(MenuTheme.color(&"page"), 8))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 14)
	add_child(margin)
	var vbox := MenuStyle.vbox(10)
	margin.add_child(vbox)
	var row := MenuStyle.title_row(vbox, "PC DISK IMAGES", 24)
	MenuStyle.close_button(row, close)
	vbox.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	MenuStyle.fat_vscroll_bar(scroll)
	_list = MenuStyle.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	vbox.add_child(MenuStyle.hint("An image stays in the disks folder when its disk is taken out of the room. Removing one is for good: "
		+ "its system and files are lost. Only the disks in THIS room are named; a disk saved in another room still points at its image."))
	if _watch != null:
		_watch.visibility_changed.connect(_on_watch_visibility_changed)


## Listed once in the tree, so a test can name its folder first.
func _ready() -> void:
	PcDisks.migrate_legacy_async()
	refresh()


func close() -> void:
	if is_instance_valid(_watch) and _watch.visibility_changed.is_connected(_on_watch_visibility_changed):
		_watch.visibility_changed.disconnect(_on_watch_visibility_changed)
	closed.emit()
	queue_free()


## The disk objects of the room, by image id: {id: [sticker names]}.
func _holders() -> Dictionary:
	var out: Dictionary = {}
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(PcPart.GROUP):
		var part := node as PcPart
		if part != null and part.kind() == "hdd" and not part.disk_id.is_empty():
			if not out.has(part.disk_id):
				out[part.disk_id] = []
			(out[part.disk_id] as Array).append(part.disk_title())
	return out


func refresh() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_armed = ""
	_armed_btn = null
	var rows := PcDisks.inventory(_disks_dir(), _holders())
	if rows.is_empty():
		_list.add_child(MenuStyle.label("No disk image yet. A disk makes its image the first time a PC with it is switched on.", 16, MenuStyle.COLOR_DESC))
		return
	for entry: Variant in rows:
		_list.add_child(_row(entry as Dictionary))
	print("[PcDisk] disk images page: %d image(s)" % rows.size())


func _row(entry: Dictionary) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", MenuStyle.rounded(MenuTheme.color(&"surface"), 6))
	var hb := MenuStyle.hbox(10)
	box.add_child(hb)
	var text := MenuStyle.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(text)
	var bytes := int(entry["bytes"])
	var head := str(entry["file"])
	if bytes > 0:
		head += "   %s" % PcDisks.size_text(bytes)
	text.add_child(MenuStyle.label(head, 17, MenuStyle.COLOR_TITLE))
	var volume := str(entry["volume"])
	if not volume.is_empty():
		text.add_child(MenuStyle.label("Named inside: %s" % volume, 14, MenuStyle.COLOR_DESC))
	var holders: Array = entry["holders"]
	var used := "On disk: %s" % ", ".join(holders) if not holders.is_empty() else "No disk of this room holds it"
	if str(entry["id"]).is_empty():
		used = "Not named like a RetroXR disk: a disk's menu renames it (never copies it) when it takes it"
	var line := MenuStyle.label(used, 14, MenuTheme.color(&"warn") if holders.is_empty() else MenuStyle.COLOR_DESC)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(line)
	var del := Button.new()
	del.name = "Delete"
	del.theme_type_variation = &"QuietButton"
	del.focus_mode = Control.FOCUS_NONE
	del.custom_minimum_size = Vector2(46, 46)
	del.add_theme_font_override("font", MenuIcons.symbols())
	del.add_theme_font_size_override("font_size", 26)
	del.add_theme_color_override("font_color", MenuIcons.TINT_DELETE)
	del.text = String.chr(MenuIcons.DELETE_FOREVER)
	del.tooltip_text = "Remove this image for good"
	del.pressed.connect(func() -> void: _on_delete(str(entry["file"]), del))
	hb.add_child(del)
	return box


## The ROM list's two-stage delete: the first tap turns the can into the warning, the second (not the same instant) removes the file.
func _on_delete(file: String, btn: Button) -> void:
	var now := Time.get_ticks_msec()
	if _armed == file and now - _armed_at >= MIN_GAP_MSEC:
		_armed = ""
		_armed_btn = null
		_serial += 1
		if PcDisks.remove_image(_disks_dir(), file):
			Activity.note("Removed %s" % file, ActivityLog.Tone.INFO, 2.5)
			# A disk that held it has nothing to show now.
			if is_inside_tree():
				for node: Node in get_tree().get_nodes_in_group(PcPart.GROUP):
					var part := node as PcPart
					if part != null and part.kind() == "hdd":
						part.refresh_disk_label()
		else:
			Activity.note("Could not remove %s" % file, ActivityLog.Tone.INFO, 3.0)
		refresh()
		return
	if _armed == file:
		return
	if is_instance_valid(_armed_btn):
		_armed_btn.text = String.chr(MenuIcons.DELETE_FOREVER)
	_armed = file
	_armed_at = now
	_armed_btn = btn
	_serial += 1
	var serial := _serial
	btn.text = String.chr(MenuIcons.ERROR)
	Activity.note("Tap again to remove %s for good" % file, ActivityLog.Tone.INFO, CONFIRM_SEC)
	get_tree().create_timer(CONFIRM_SEC).timeout.connect(func() -> void:
		if _serial == serial and is_instance_valid(btn):
			_armed = ""
			_armed_btn = null
			btn.text = String.chr(MenuIcons.DELETE_FOREVER))
