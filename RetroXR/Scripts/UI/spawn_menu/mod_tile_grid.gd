## ModTileGrid — the MODS tab's tiles, in rows that reach the panel's edge.
##
## The tiles were one fixed size in a plain HFlowContainer, so a row rarely ended
## at the panel's edge and what was left over stood as a gutter either side. The
## number of tiles on a row is still decided by the tile's own width (a wider
## menu fits more, it does not blow three tiles up), but the row's spare width is
## now shared among them, up to GROW times that width. The picture keeps its
## shape as the tile widens, so the tile grows taller by what its picture does.
##
## A tile is any Control; one that carries a "picture" meta (the Control whose
## minimum height is the picture's) has that scaled with it.
class_name ModTileGrid
extends HFlowContainer

const GAP := 12
## How far past its own width a tile may be stretched to fill a row.
const GROW := 1.3

var tile_w := 304
var tile_h := 296
var art_h := 164
## This grid's own limit on stretching a tile (GROW unless set_shape says).
var grow := GROW
## The width every tile has now, 0 before the grid was first laid out.
var _each := 0.0


func _init(width: int = 304, height: int = 296, picture: int = 164) -> void:
	tile_w = width
	tile_h = height
	art_h = picture
	add_theme_constant_override("h_separation", GAP)
	add_theme_constant_override("v_separation", GAP)
	# What a capped row leaves over is split either side; the last row lines up
	# under the one above it, not in the middle by itself.
	alignment = FlowContainer.ALIGNMENT_CENTER
	last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_BEGIN


## Change what a tile is (a picture tile, or a one-line row) and lay the grid
## out again. `picture` 0 is a tile whose height does not follow its width.
func set_shape(width: int, height: int, picture: int, stretch: float = GROW) -> void:
	tile_w = width
	tile_h = height
	art_h = picture
	grow = stretch
	_each = 0.0
	_fit()
	if _each <= 0.0:
		for child: Node in get_children():
			if child is Control:
				_size_tile(child as Control)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()
	elif what == NOTIFICATION_CHILD_ORDER_CHANGED:
		# A tile added since the last fit takes the width the others have. Not
		# child_entered_tree: that is only sent once the grid is in the tree, and
		# a page is filled before it is.
		for child: Node in get_children():
			if child is Control and not is_equal_approx((child as Control).custom_minimum_size.x,
					_each if _each > 0.0 else float(tile_w)):
				_size_tile(child as Control)


## How many tiles a row `width` wide holds, and how wide each then is.
static func fit(width: float, tile: float, gap: float = GAP, grow: float = GROW) -> Vector2:
	var cols := maxi(1, int((width + gap) / (tile + gap)))
	var each := floorf((width - gap * (cols - 1)) / cols)
	return Vector2(cols, clampf(each, tile, floorf(tile * grow)))


func _fit() -> void:
	if size.x <= 0.0:
		return
	var each := fit(size.x, tile_w, GAP, grow).y
	if is_equal_approx(each, _each):
		return
	_each = each
	for child: Node in get_children():
		if child is Control:
			_size_tile(child as Control)


## A tile whose inside was put in after the grid placed it (ModTileKeeper): its
## picture takes the height the others have.
func fit_tile(tile: Control) -> void:
	_size_tile(tile)


func _size_tile(tile: Control) -> void:
	var each := _each if _each > 0.0 else float(tile_w)
	var art := roundf(art_h * each / tile_w)
	tile.custom_minimum_size = Vector2(each, tile_h - art_h + art)
	# get_meta's default cannot be null (Godot reads that as "no default").
	if not tile.has_meta("picture"):
		return
	var picture: Variant = tile.get_meta("picture")
	if picture is Control and is_instance_valid(picture):
		(picture as Control).custom_minimum_size.y = art
