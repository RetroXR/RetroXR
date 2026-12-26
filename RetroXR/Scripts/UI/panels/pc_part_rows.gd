## PcPartRows — the Parts Installed section of a modular PC's System tab: every place a part goes and what is in it, an
## empty one said so, and what the PC still needs before it starts. Built under the Power section (its MAIN POWER switch is what a player
## looks for first, and this list is long), and redrawn whenever
## a part goes in or comes out (RetroSystemModelPCModular.build_changed).
class_name PcPartRows
extends VBoxContainer

const EMPTY := "Empty"

var _model: RetroSystemModelPCModular = null
var _grid: GridContainer = null
var _missing: Label = null


## The section for `model` in `ui`'s System tab, made the first time and refreshed after; removed for a machine that is
## not a PC of parts. Returns it, or null.
static func ensure_in(ui: Control, model: Node) -> PcPartRows:
	if ui == null:
		return null
	var pc := model as RetroSystemModelPCModular
	var existing := ui.find_child("PcPartRows", true, false) as PcPartRows
	if existing != null:
		if pc != null and existing._model == pc:
			existing.refresh()
			return existing
		existing.get_parent().remove_child(existing)
		existing.queue_free()
	if pc == null:
		return null
	var power := ui.find_child("PowerRows", true, false)
	var parent := power.get_parent() as Container if power != null else PowerMenuRows._system_rows_of(ui)
	var rows := PcPartRows.new()
	rows.name = "PcPartRows"
	rows.add_theme_constant_override("separation", 4)
	rows._model = pc
	parent.add_child(rows)
	if power != null:
		parent.move_child(rows, power.get_index() + 1)
	rows._build()
	return rows


func _build() -> void:
	add_child(MenuStyle.header("Parts Installed"))
	_missing = MenuStyle.label("", 18, MenuStyle.COLOR_TITLE)
	_missing.name = "PartsMissing"
	_missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_missing)
	_grid = GridContainer.new()
	_grid.name = "PartsGrid"
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 4)
	add_child(_grid)
	add_child(MenuStyle.spacer(8))
	_model.build_changed.connect(refresh)
	refresh()


## What is in a place, without the words its row already says ("Motherboard: Slot 1 PCI (1998)"); a hard disk by the
## name and size on its sticker.
static func part_text(part: PcPart) -> String:
	if part == null:
		return EMPTY
	if part.kind() == "hdd":
		return "%s (%s)" % [part.disk_title(), part.disk_size_line()]
	var text := PcPartCatalog.label_of(part.part_id)
	var colon := text.find(": ")
	text = text.substr(colon + 2) if colon >= 0 else text
	return text.left(1).to_upper() + text.substr(1) if part.kind().begins_with("floppy") else text


func refresh() -> void:
	if _grid == null or not is_instance_valid(_model):
		return
	for old: Node in _grid.get_children():
		_grid.remove_child(old)
		old.queue_free()
	for place: Array in _model.part_places():
		var part := place[1] as PcPart
		_grid.add_child(MenuStyle.label(str(place[0]), 18, MenuStyle.COLOR_DESC))
		var what := MenuStyle.label(part_text(part), 18, MenuStyle.COLOR_DESC if part == null else MenuStyle.COLOR_TITLE)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_grid.add_child(what)
	var gaps := _model.problems()
	_missing.visible = not gaps.is_empty()
	_missing.text = "" if gaps.is_empty() else "Will not start: " + ", ".join(PackedStringArray(gaps))
