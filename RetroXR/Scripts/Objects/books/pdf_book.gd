## PDFBook — A VR-holdable book that displays PDF pages.
##
## Spawn via spawn menu (manual button) or instantiate and call load_pdf().
class_name PDFBook
extends XRToolsPickable

## The book's page size changed: a resize, or a (re)load with new pages.
signal dimensions_changed

## Bounds of size_scale, shared with the settings slider.
const SIZE_MIN := 0.1
const SIZE_MAX := 2.5

## Path to the PDF file to display.
@export_global_file("*.pdf", "*.cbz", "*.epub") var pdf_path: String = "":
	set(value):
		pdf_path = value
		if not _loading and is_inside_tree() and not pdf_path.is_empty():
			load_pdf(pdf_path)

## Render DPI — higher = sharper but more memory. 150 is good for Quest.
@export_range(72, 300) var render_dpi: int = 150

## Half-page mode for scanned two-page spreads: each source page is split down
## the middle into two book pages (left half first, then right half).
@export var half_page_mode: bool = false:
	set(value):
		if half_page_mode == value:
			return
		half_page_mode = value
		if not _loading and is_inside_tree() and not pdf_path.is_empty():
			load_pdf(pdf_path)

## Which way the book reads. RIGHT_TO_LEFT (manga) is the same book turned the
## other way round: its content runs backwards through the pages and it starts
## shut on its back, so the spine is on the right, the cover is the content's
## first page and every spread shows its right page first. Nothing in the page
## turn is mirrored: a forward read is a turn from the left (turn_page_backward).
## An odd page count gets a blank back cover, so the content's first page is
## still the front cover. Shared like half pages, as it changes what is on a page.
enum ReadingDirection { LEFT_TO_RIGHT, RIGHT_TO_LEFT }

@export var reading_direction: ReadingDirection = ReadingDirection.LEFT_TO_RIGHT:
	set(value):
		if reading_direction == value:
			return
		reading_direction = value
		print("[PDFBook] reading direction -> %s" % ("right to left" if value == ReadingDirection.RIGHT_TO_LEFT else "left to right"))
		if not _loading and is_inside_tree() and not pdf_path.is_empty():
			load_pdf(pdf_path)

## Fixed book height in meters (width is derived from PDF aspect ratio).
@export var book_height: float = 0.25

## Uniform size multiplier (aspect ratio always preserved). Driven live by the
## settings-panel slider; also restored from saves and synced in multiplayer.
@export_range(0.1, 2.5) var size_scale: float = 1.0:
	set(value):
		size_scale = clampf(value, SIZE_MIN, SIZE_MAX)
		if not _loading and is_inside_tree() and _page_count > 0:
			_apply_dimensions()

## Paper stock. Coating fills the fibre and flattens the surface, so a gloss
## finish is not just shinier — it is smoother, more even, and more opaque.
## Magazines and most game manuals are coated, so GLOSS is the default.
enum PaperFinish { MATTE, SATIN, GLOSS }

@export var paper_finish: PaperFinish = PaperFinish.GLOSS:
	set(value):
		paper_finish = value
		if is_inside_tree() and _page_count > 0:
			_apply_paper_finish()

## How limp the book is in the hand: 0 is the rigid board it used to be, 1 a
## magazine. Thickness still matters on top of this — a four-leaf manual flops
## further than a 150-leaf book at the same setting. See book_flop.gd.
@export_range(0.0, 1.0) var floppiness: float = 0.7:
	set(value):
		floppiness = clampf(value, 0.0, 1.0)
		if is_inside_tree() and _page_count > 0:
			_refresh_flop()

## Hardback physics: the covers are boards. They do not bend and open only just
## past flat, so the book lies open in the hand instead of drooping; it still
## swings toward shut when turned over, and its pages still fan. Off by default —
## most of what ends up in this room is manuals and magazines. Set from the
## book's options panel and saved with it; like the rest of the flop it is
## cosmetic and local, so it is not sent to other players.
@export var hardback: bool = false:
	set(value):
		hardback = value
		if is_inside_tree() and _page_count > 0:
			_refresh_flop()

## Number of pages to pre-render ahead/behind the current spread.
@export var prefetch_pages: int = 6

# ── Internal state ────────────────────────────────────────────────────────────

enum BookState { CLOSED, OPEN, LAST_PAGE }
enum _Format { PDF, CBZ, EPUB, REMOTE }

const EPUB_PROVIDER := preload("res://Scripts/Data/epub/epub_page_provider.gd")
var _epub_provider: Node = null
## A book read straight off a server (kavita://chapter/<id>, komga://book/<id>), pages
## fetched as turned. A KavitaPages or a KomgaPages (RemotePages picks).
var _remote: RefCounted = null
## The page (0-based content page) a streamed book was left on, from its server: the book stays shut and the
## first time it is opened it opens THERE (a bookmark). -1 = none. Only a freshly spawned book gets one.
var _bookmark_page := -1
var _epub_generation := 0

var _state: BookState = BookState.CLOSED
var _format: _Format = _Format.PDF
var _page_count: int = 0
## Pages that hold content. Equal to _page_count but for a right-to-left book of
## an odd count, whose book page 0 (its back cover) is blank.
var _content_count: int = 0
var _leaf_count: int = 0

## Current spread index. When open, the left page shows leaf[current_leaf].back,
## and the right page shows leaf[current_leaf+1].front.
## 0 = cover just opened (left = page 1, right = page 2).
var _current_leaf: int = 0

var _renderer: RefCounted = null  # PDFRenderer instance (PDF only)
var _cbz_entries: Array[String] = []  # sorted image filenames inside the CBZ (CBZ only)
var _cbz_path: String = ""            # stored for per-task ZIPReader opens (CBZ only)
var _page_width: float = 0.0
var _page_height: float = 0.0
var _book_width: float = 0.0  # single page width in meters (scaled)
var _base_width: float = 0.0   # unscaled dimensions (size_scale = 1.0)
var _base_height: float = 0.0
var _export_height: float = 0.25   # pristine book_height (CBZ sizing base)
var _pending_page: Dictionary = {}  # {state, leaf} to apply once loaded
## A game case holds the book shut in its lid, where it is hidden and not read: no page turns under a fingertip,
## the trigger, the pointer or the E/Q keys, and its options panel is not offered, until it is taken out
## (set_pages_locked). Hiding it and clearing `enabled` switched none of that off: a reach for the manual in a
## case turned a page nobody could see.
var _pages_locked := false

# Texture cache (page_index -> ImageTexture)
var _texture_cache: Dictionary = {}

# PNG disk cache directory
var _cache_dir: String = ""

# Page mesh nodes (set up in _ready or after scene load)
@onready var _cover_mesh: MeshInstance3D = $Cover
@onready var _back_cover_mesh: MeshInstance3D = $BackCover
@onready var _left_stack: MeshInstance3D = $LeftStack
@onready var _left_stack_top: MeshInstance3D = $LeftStack/LeftStackTop
@onready var _right_stack: MeshInstance3D = $RightStack
@onready var _right_stack_top: MeshInstance3D = $RightStack/RightStackTop
@onready var _spine_node: Node3D = $Spine
@onready var _spine_mesh: MeshInstance3D = $Spine/SpineMesh
@onready var _active_leaf_container: Node3D = $ActiveLeafContainer
@onready var _options_panel: BookOptionsPanel = $BookOptionsPanel

# The currently active turning leaf
var _active_leaf: MeshInstance3D = null
var _is_turning: bool = false
var _turn_direction: int = 0  # 1 = forward, -1 = backward

# ── Hand-driven page fold ─────────────────────────────────────────────────────

## Fraction of a page, measured in from the fore edge, that can be gripped. The
## inner strip is deliberately left alone: the grab zones sit on the pointer
## layer, which outranks a pickable, so a full-page zone would leave the laser
## no way to pick the book up at all.
const GRAB_BAND := 0.65
## The tightest a pulled page will curl, and the broadest curve worth solving for.
## The floor was 3 mm — a crease, which is what made a turn look folded; paper
## this size rolls at about a centimetre. The ceiling is only there to keep the
## arithmetic finite: a barely-lifted sheet is a very large radius, and that is
## the point.
const CURL_MIN := 0.009
const CURL_MAX := 1.5
## How reluctant a lifted page is to bow rather than hinge (radians: the bow it
## gives up to stiffness). See _solve_leaf_lift.
## The hand's bearing about the gutter (90 = straight over it) across which a
## lifted leaf gives way to the rolled-over one...
const LIFT_HANDS_OVER_FROM := deg_to_rad(95.0)
const LIFT_HANDS_OVER_TO := deg_to_rad(150.0)
## ...but only as the hand comes DOWN onto the far page: fully handed over below
## the first height above it, not at all above the second. Measured against the
## other bands in _solve_leaf_lift's comment; the ONLY one that follows a page
## held at 5 cm, which is where a page is carried over the spine.
const LIFT_LANDS_BELOW := 0.02
const LIFT_HELD_ABOVE := 0.05
const LIFT_BOW_STIFFNESS := 0.5
## By this much lift a page is being raised, not corner-folded.
const LIFT_STEERS_STRAIGHT := deg_to_rad(12.0)
## How much looser the crease is at the spine end than at the fore edge. Kept
## gentle: a strong taper lands the flipped half of the page at visibly
## different heights along its length.
const CURL_TAPER := 0.5
## Crease radius a completed turn closes down to. The flipped page ends up
## 2 x this above the stack it lands on, so it has to be small enough to read as
## flush — CURL_MIN would leave it floating 6 mm proud.
const CURL_CLOSED := 0.0004
## How close to the gutter the fold line may get before the binding stops it.
const FOLD_GUTTER_MARGIN := 0.004
## Fold progress past which letting go completes the turn instead of undoing it.
const TURN_COMMIT := 0.5
const LEAF_SETTLE_TIME := 0.28
## A page let go with more lift than this finishes on its hinge (falls over)
## rather than by the roll. See _settle_leaf.
const SETTLE_FALLS_OVER_ABOVE := deg_to_rad(5.0)
## A replayed remote turn covers the whole page, so it runs slower than the
## settle that finishes a drag already most of the way over.
const REMOTE_TURN_TIME := 0.45
## Q / E on a held book play the same turn, quicker: a key is a flick.
const KEY_TURN_TIME := 0.3
## Most sheets a run of key presses keeps in the air at once.
const MAX_FLIGHTS := 12
## Gap between a spread page and the block it lies on. Was 0.8 mm to keep the
## two off each other in the depth buffer, which is most of a nine-leaf stack —
## the page floated clear of its own block and had that much further to dive.
## Depth is written properly now, so one leaf's worth is plenty.
const LEAF_Z_GAP := 0.00015
## Clearance between the turning leaf and whichever page is under it. Both the
## page it uncovers and the page it lands on sit exactly at _page_plane_z(), so
## without this the leaf is coplanar with them and z-fights — the two pages
## interleave in patches and the one underneath appears to be pulled through.
const LEAF_LIFT := 0.0006

var _grab_right: PageGrab = null
var _grab_left: PageGrab = null
var _grab_dir: int = 0                     # 0 = no page in hand
var _grab_anchor: Vector2 = Vector2.ZERO   # gripped point, leaf-local metres
var _fold_origin: Vector2 = Vector2.ZERO
var _fold_normal: Vector2 = Vector2.RIGHT
var _curl_radius: float = CURL_MIN
var _curl_taper: float = CURL_TAPER
## How far the turning leaf has swung up about the gutter to follow the hand, in
## radians. The fold rolls a page over FLAT; on its own it cannot lift one, and a
## hand pulling a page up or out left the paper lying on the book 10-35 cm away.
var _leaf_lift: float = 0.0
## The turning leaf is a hardback's board (a cover, with `hardback` on): it turns on
## its hinge alone, by a hand, a pointer or a key alike, and never curls as paper.
var _leaf_rigid := false
## How far the gripped spot has been carried toward the far side, 0..1 (0.5 = over
## the gutter). What decides whether letting go completes the turn.
var _grip_travel: float = 0.0
## The dragging hand's distance out from the gutter on the flat book, signed toward
## the page's own half. Negative once it is over the far one.
var _hand_across: float = 0.0
var _leaf_tween: Tween = null
var _sfx: PageSfx = null
var _grab_ctrl: XRController3D = null
## Set while replaying a turn somebody else made: the spread to land on when
## the animation finishes, instead of stepping locally and echoing it back.
var _animate_target: Dictionary = {}
var _loading: bool = false  # re-entry guard for load_pdf ↔ setter

# VR page turning
var _controllers: Array = []
var _turn_cooldown: float = 0.0
const SPINE_WIDTH := 0.0035         # width of the spine binding strip at size_scale 1 (_spine_width)
const LEAF_THICKNESS := 0.0001      # meters of depth per leaf (~0.1mm, realistic paper)
const COVER_THICKNESS := 0.004      # combined depth contribution of front + back covers
const COVER_GAP := 0.001            # gap between page stack face and cover quad
const STACK_BASE_DEPTH := 0.005     # BoxMesh baseline depth used as scale divisor
const ZFIGHT_MARGIN := 0.0005       # tiny margin to prevent Z-fighting on coplanar faces
const HINT_LABEL_OFFSET := 0.02     # distance outside the book edge for hint labels
const PAGE_GRAB_LIFT := 0.001       # how far a page-turn zone's pointer box stands over the top of the book

# ── Paper rendering ───────────────────────────────────────────────────────────

const PAPER_SHADER := preload("res://Shaders/paper.gdshader")
const EDGE_SHADER := preload("res://Shaders/page_edge.gdshader")
const SPINE_SHADER := preload("res://Shaders/spine.gdshader")

## Grid resolution of the resting spread pages and of the leaf being turned.
## The resting pages only carry the smooth rest bow; the turning leaf has to
## resolve a crease of radius ~1 cm, so it gets a much finer grid. Quest runs
## roughly half the density (the arcade scene is already over frame budget).
const SPREAD_SUBDIV_DESKTOP := Vector2i(12, 8)
const SPREAD_SUBDIV_QUEST := Vector2i(8, 6)
const LEAF_SUBDIV_DESKTOP := Vector2i(32, 22)
const LEAF_SUBDIV_QUEST := Vector2i(20, 14)

## Vertex displacement does not update a mesh's culling bounds, so every paper
## surface gets an explicit custom_aabb sized to the worst-case curl envelope —
## without it a folded page vanishes as soon as the book's origin leaves the
## frustum (the same trap verlet_rope.gd hit with surface_update_vertex_region).
##
## The depth is the whole page width each way: a half hanging off a raised spine
## swings its fore edge that far out of the plane. It was 16 cm, sized for the
## fold alone, and a drooped half would have been culled the moment the book's
## origin left the view.
const PAPER_AABB_MARGIN := 0.02

# ── Flop: how the book hangs in the hand ──────────────────────────────────────
#
# BookFlop solves a few pendulum angles per half; paper_flop.gdshaderinc wraps
# every surface on that half round them. Purely cosmetic and purely local: the
# collision box and the pointer target stay flat, nothing is saved, and nothing
# crosses the network — each peer hangs its own copy from the held pose it is
# already sent, for the same reason the fold is never streamed.

## Loose leaves per side that can peel off and fan when the book is tipped over.
## Prefetch keeps three leaves either side of the spread in the texture cache,
## so the fan never has to wait for a render on desktop.
const FAN_LEAVES_DESKTOP := 3
const FAN_LEAVES_QUEST := 2
## A fan leaf is drawn once it has peeled this far, and hidden again below the
## second figure. Closed flat it is coplanar with the page under it.
const FAN_SHOW := deg_to_rad(1.5)
const FAN_HIDE := deg_to_rad(0.6)
## How far apart the loose leaves lie on their block. The top one must stay
## UNDER where a turned page lands (LEAF_LIFT above the block, a leaf's gap
## clear): at 0.3 mm the top leaf sat 0.9 mm up, and a page coming down to rest on
## the fan was drawn under it near the spine, then popped on top as it landed.
const FAN_LIFT := (LEAF_LIFT - LEAF_Z_GAP) / FAN_LEAVES_DESKTOP
## Each sheet's place in its half's pile for paper.gdshader's stack_layer, which
## draws an upper sheet over a lower one wherever the two come within a fraction of
## a millimetre (by the spine, mostly). Bottom to top: the block's page, a leaf
## lying down into the block, the loose leaves, the page being turned.
const STACK_BLOCK_TOP := 1.0
const STACK_SETTLING := 1.5
const STACK_FAN_DEEPEST := 2.0
const STACK_TURNING := STACK_FAN_DEEPEST + FAN_LEAVES_DESKTOP + 1.0
## paper.gdshader's STACK_STEP: metres towards the eye per place in the pile.
const STACK_STEP := 0.0005
## paper.gdshader's spine_density: the sheets at rest, whose few columns are
## spread over the whole page (4x as dense at the spine, 1.75x as sparse at the
## fore edge), and the turning page, which needs its columns out at the curl too.
const SPINE_DENSITY_REST := 0.75
const SPINE_DENSITY_TURNING := 0.5
## How long the leaf a landing page pushes out of the fan takes to lie down on
## the block.
const FAN_SETTLE_TIME := 0.4
## Where on a turning sheet its height over each half is measured, as fractions
## of the page from the gutter (u) and from the bottom (v). The strip nearest the
## binding is left out: there every sheet dives into the gutter, and the angle a
## few millimetres out says nothing about where the page is.
const FAN_LID_U: Array[float] = [0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1.0]
const FAN_LID_V: Array[float] = [0.0, 0.5, 1.0]
## How far clear of the top loose leaf a page in mid-turn keeps (metres).
const RIDE_CLEARANCE := 0.001
## How far below the page being turned the leaves left under it are held (radians
## at the binding). Held AT its peel, the next one up came to rest exactly where
## the page was and only the leaves' spacing kept them apart by the spine, where
## the page dipped 0.4 mm under the page it was uncovering as it began to lift.
const TURN_LID_MARGIN := 0.05

var _flop := BookFlop.new()
## Every paper surface and block on the book, with the side it hangs from:
## [ShaderMaterial, dir]. Rebuilt whenever the layout changes.
var _flop_sheets: Array = []
var _flop_blocks: Array = []
var _flop_pushed: Array[Vector4] = [Vector4(INF, INF, INF, INF), Vector4(INF, INF, INF, INF)]
## Where the layout put the binding, before the sag of a two-handed hold moves it.
var _spine_rest_z := 0.0
var _fan_root: Node3D = null
## Index 0 = left, 1 = right, as in BookFlop.
var _fan_leaves: Array = [[], []]
var _fan_shown: Array[int] = [0, 0]
## Per side: the leaf a landing page pushed out of the fan, settling down onto the
## block (_settle_fan_leaf), its tween, and how far up it still is.
var _fan_settle: Array = [null, null]
var _fan_settle_tween: Array = [null, null]
var _fan_settle_peel: Array[float] = [0.0, 0.0]

# ── What the pages meet ───────────────────────────────────────────────────────
#
# Thermal paper's way (GbPrinter._find_obstacles, GbPrintoutFlop): short rays
# from the pages as drawn find the room as patches of surface, which are kept
# where they are in the ROOM and placed against the book every tick, so a book
# swung onto a table meets it that tick, not when the rays next look. Every free
# fingertip is a round obstacle. BookFlop pushes its own angles out of both
# (_collide), so a hanging half lies along a table, stops against a wall and is
# lifted by a finger, and the block still bends with the page on it. Only while
# a hand holds the book: a book that is put down relaxes flat, as it always has.

## The room and loose objects (layers 1 and 3), as the infrared window's line of
## sight. Not hands, nor the player's body, nor anything held (layer 17): the
## hand holding it would drag it through the pages.
const ROOM_MASK := 0b101
## Down from each point of a page, how far a surface is looked for, and from how
## far above the point (one the page has already sunk a little into).
const ROOM_DROP := 0.12
const ROOM_LIFT := 0.015
## How far across itself a surface a ray found reaches: about half the distance
## between the points (BookFlop.CONTACT_S), so a patch found at a table's edge
## does not reach out into the air past it (the printer's lesson at 4 cm). The
## same for one found between two points: at 4 cm, a book laid with its binding
## at a table's edge clipped the corner from the binding to its first point, and
## the half past the edge was held out level over nothing instead of hanging.
const ROOM_REACH := 0.025
## How far behind a surface a point may be and still be pushed out of it
## (GbThermalRibbon.PATCH_DEPTH, a little deeper: a book swung onto a table moves
## faster than paper hanging off a printer).
const ROOM_DEPTH := 0.04
## Ticks with nothing met before the log says the pages are clear again.
const CONTACT_LOG_QUIET := 45

## Per row of each half (index = side * rows + row), the hits its rays last found
## (_cast_row). One row is looked at per tick, round the four.
var _room_rows: Dictionary = {}
var _room_next := 0
## Nothing of the room within reach at the last look (_room_near), and the query
## that looks.
var _room_empty := false
var _near_query: PhysicsShapeQueryParameters3D = null
var _contact_said := false
var _contact_quiet := 0

## How deep the gutter valley runs, as a fraction of the stack on that side.
## A thick book has a deep valley and a thin magazine barely any, so this cannot
## be a constant — at a fixed 4 mm a 110-page magazine's pages dove clean
## through its own back cover.
const GUTTER_DIVE_RATIO := 0.6
const GUTTER_DIVE_MAX := 0.008

## Rest shape of a sheet, shared with the block it lies on so the two cannot
## disagree (paper_rest.gdshaderinc). Set explicitly rather than left to the
## shader defaults, because page_edge.gdshader has to be handed the same values.
const REST_BOW := 0.0025
const REST_DROOP := 0.0015
const REST_EDGE_CURL := 0.002
const REST_GUTTER_FALLOFF := 12.0

# Async page rendering
var _render_mutex := Mutex.new()
var _pending_renders: Dictionary = {}  # page_index -> true


## The book is not yet as a picture of it shut will show it: its file is still
## being opened (or waits to be tried again), or a board's own page is still
## being rendered. A tile's picture of it waits for this (MenuThumbBaker). Only
## the two boards count: it was every page asked for, the fifteen fetched ahead
## among them, and a book never read before (one just downloaded, with no page
## cache) was still rendering those when the baker gave up and kept a cover
## saying "Loading page" (2026-12-06).
func picture_pending() -> bool:
	if pdf_path.is_empty():
		return false
	if _page_count == 0:
		return not _load_failed
	return _pending_renders.has(0) or _pending_renders.has(_page_count - 1)


## The file would not open and nothing will try it again.
var _load_failed := false
## Worker tasks nobody has waited on yet. The pool keeps a finished task, and the
## lambda it ran, until somebody does; left to engine shutdown that lambda is
## destroyed after GDScript is, and the process segfaults on quit.
var _render_tasks: Array[int] = []
## Decoded pages waiting for the one step that has to happen on the main thread:
## [page index, Image]. Drained by _drain_uploads().
var _upload_queue: Array[Array] = []

# Loading placeholder texture
var _loading_texture: ImageTexture = null

# 1-pixel-wide colour strip taken from the cover's inner edge, wrapped around
# the binding by spine.gdshader. Built once per loaded book.
var _spine_strip: ImageTexture = null
# Its pixels, handed over by the cover's worker where pages arrive compressed.
var _cover_strip_image: Image = null

# Hint labels for page turning
var _next_label: Label3D = null
var _prev_label: Label3D = null

# Multiplayer download status (shown while NetObjectSync fetches the file)
var _net_status_label: Label3D = null


## Show or clear a floating status line above the book ("" hides it). Called by
## NetObjectSync while the backing PDF is being transferred from the host, and
## by _show_load_failure() when the file will not open at all — in a headset a
## push_error is invisible, and a silent navy slab reads as "still loading".
func net_set_download_status(text: String) -> void:
	if text.is_empty():
		if _net_status_label:
			_net_status_label.visible = false
		return
	if _net_status_label == null:
		_net_status_label = Label3D.new()
		_net_status_label.font_size = 40
		_net_status_label.pixel_size = 0.001
		_net_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_net_status_label.no_depth_test = true
		_net_status_label.modulate = Color(1.0, 0.9, 0.4)
		_net_status_label.outline_modulate = Color(0, 0, 0, 0.8)
		_net_status_label.outline_size = 6
		_net_status_label.position = Vector3(0, book_height * 0.8 + 0.05, 0)
		add_child(_net_status_label)
	_net_status_label.text = text
	_net_status_label.visible = true


## The trigger drags a page (see page_grab.gd), so it can't double as the
## push-out modifier. Catching a book back off the laser still works. Queried by
## function_pickup._handoff_eligible.
func wants_ray_handoff() -> bool:
	return false


func _ready() -> void:
	super._ready()
	_export_height = book_height   # pristine value: the CBZ sizing base
	# The spread pages bend; PickableHighlight's inverted-hull copy would not,
	# so a bowed or folded page would poke through its own flat outline shell.
	# They sit inside the stack silhouette anyway, so the book still outlines
	# completely from the stacks, covers and spine.
	_left_stack_top.add_to_group("outline_exclude")
	_right_stack_top.add_to_group("outline_exclude")
	# The flop tick is armed by being picked up and switches itself off once the
	# book has been put down and come to rest: a room holds a lot of books, and
	# one lying on a shelf must cost nothing.
	set_physics_process(false)
	picked_up.connect(_on_flop_picked_up)
	# A book is a two-handed object: one hand on each end is how anybody steadies
	# a limp magazine to read it. GRIP takes hold; TRIGGER is still the page.
	second_hand_grab = SecondHandGrab.SECOND
	_create_loading_texture()
	_create_hint_labels()
	_build_page_grabs()
	_sfx = PageSfx.new()
	_sfx.name = "PageSfx"
	add_child(_sfx)
	await get_tree().process_frame
	# Removed during that frame (a preview thrown away, a room change): get_tree() is null now.
	if not is_inside_tree():
		return
	for node: Node in XrControllers.all(get_tree()):
		_controllers.append(node as XRController3D)
	if not pdf_path.is_empty():
		load_pdf(pdf_path)


## Toggle the floating book settings panel (mirrors VCRPlayer.toggle_options_ui).
## Called by SpawnMenuController when the menu button is pressed while pointing
## at this book.
func toggle_options_ui(camera: Node3D) -> void:
	if _pages_locked and not _options_panel.visible:
		return
	if _options_panel.visible:
		_options_panel.hide_panel()
	else:
		_options_panel.show_for(self, camera)


## Open a PDF or CBZ file and configure the book.
func load_pdf(path: String) -> void:
	_cleanup()
	_load_failed = false
	_loading = true
	pdf_path = path
	_loading = false

	var ext := path.get_extension().to_lower()
	if RemotePages.is_remote(path):
		_load_remote(path, _epub_generation)
	elif ext == "epub":
		_load_epub(path, _epub_generation)
	elif ext == "cbz":
		_load_cbz(path)
	else:
		_load_pdf_internal(path)


func _load_epub(path: String, generation: int) -> void:
	_format = _Format.EPUB
	var provider := EPUB_PROVIDER.new()
	_epub_provider = provider
	add_child(provider)
	net_set_download_status("Preparing book…")
	var ok: bool = await provider.prepare(path)
	if generation != _epub_generation or not is_instance_valid(provider):
		return
	net_set_download_status("")
	if not ok:
		_fail_or_retry(path, "Could not open EPUB")
		return
	_page_count = provider.pages.size()
	# A book of pictures takes its pictures' shape; a book of text keeps the
	# text page's (the renderer lays text out at 0.65).
	var aspect: float = provider.picture_aspect()
	_apply_reading_direction()
	_page_width = aspect if aspect > 0.0 else 0.65
	_page_height = 1.0
	_base_height = _export_height
	_base_width = _export_height * _page_width
	if aspect > 0.0:
		print("[PDFBook] EPUB of pictures: page shape %.3f from its art" % aspect)
	# Pages are cached like a PDF's, so a page read once comes off disk on the pool.
	# The file's time and the layout's version are in the name: a changed book or
	# a new layout is a new cache.
	_cache_dir = "user://pdf_cache/" + ("%s\n%d\nepub%d" % [path, FileAccess.get_modified_time(path),
		EPUB_PROVIDER.LAYOUT_VERSION]).md5_text() + "/"
	DirAccess.make_dir_recursive_absolute(_cache_dir)
	_start_closed()
	_apply_dimensions()
	_consume_pending_page()


func _load_pdf_internal(path: String) -> void:
	_format = _Format.PDF
	_renderer = ClassDB.instantiate("PDFRenderer")
	if not _renderer:
		push_error("[PDFBook] PDFRenderer class not available. Is the GDExtension loaded?")
		_show_load_failure("Manual viewer unavailable")
		return

	# PDFium opens the path itself, so a Godot path (user://, as Kavita's
	# downloads are) must be made a real one first.
	if not _renderer.open(ProjectSettings.globalize_path(path)):
		push_error("[PDFBook] Failed to open PDF: %s" % path)
		_renderer = null
		_fail_or_retry(path, "Could not open\n%s" % path.get_file())
		return

	_page_count = _renderer.get_page_count()
	if _page_count == 0:
		push_warning("[PDFBook] PDF has 0 pages: %s" % path)
		_renderer.close()
		_renderer = null
		_show_load_failure("Manual is empty")
		return

	var size: Vector2 = _renderer.get_page_size(0)
	_page_width = size.x
	_page_height = size.y

	# Half-page mode: each source page yields two book pages of half the width.
	if half_page_mode:
		_page_count *= 2
		_page_width /= 2.0

	_apply_reading_direction()

	# Size from the ASPECT RATIO only, never from the declared page box.
	#
	# A scraped manual's page box is almost never a physical size — it is
	# usually the scan's pixel dimensions taken as 72 dpi. Across the manuals on
	# hand that gave a Game Boy Advance booklet at 508 x 381 mm and a Nintendo
	# Power at 88 x 118 mm, off in both directions, so a plausibility window
	# does not save it: 88 x 118 looks like a perfectly reasonable book. The
	# scan's aspect ratio does survive, so use that and normalise the height,
	# exactly as the CBZ path has always done. size_scale is the knob for
	# anything that wants to be bigger or smaller.
	var aspect := _page_width / maxf(_page_height, 1.0)
	_base_height = _export_height
	_base_width = _export_height * aspect

	_cache_dir = "user://pdf_cache/" + pdf_path.md5_text() + _cache_suffix()
	DirAccess.make_dir_recursive_absolute(_cache_dir)

	_start_closed()
	_apply_dimensions()
	_consume_pending_page()

	print("[PDFBook] Loaded PDF: %s (%d pages, %d leaves, %.2f x %.2f m)" % [
		pdf_path, _page_count, _leaf_count, _book_width, book_height])


## A comic or PDF on a server (Kavita or Komga), read without downloading it: the
## page count and shape come from the server, the pages as they are wanted
## (_request_page_render).
func _load_remote(path: String, generation: int) -> void:
	_format = _Format.REMOTE
	var remote := RemotePages.for_path(path)
	if remote == null:
		push_warning("[PDFBook] %s names no known server" % path)
		_show_load_failure("This book's server is not one RetroXR knows")
		return
	_remote = remote
	var server: String = remote.server_name()
	net_set_download_status("Opening from %s%s" % [server, char(8230)])
	var why: String = await remote.open(self, path)
	if generation != _epub_generation or _remote != remote:
		return
	net_set_download_status("")
	if not why.is_empty():
		push_warning("[PDFBook] %s: %s" % [path, why])
		_show_load_failure(why)
		return
	_page_count = remote.page_total
	_page_width = float(remote.page_size.x)
	_page_height = float(remote.page_size.y)
	if half_page_mode:
		_page_count *= 2
		_page_width /= 2.0
	_apply_reading_direction()
	_base_height = _export_height
	_base_width = _export_height * (_page_width / maxf(_page_height, 1.0))
	# The server, the book and its version: a book id alone is only unique on its
	# own server (KavitaPages.cache_key, KomgaPages.cache_key).
	_cache_dir = "user://pdf_cache/" + remote.cache_key() + _cache_suffix()
	DirAccess.make_dir_recursive_absolute(_cache_dir)
	_start_closed()
	_apply_dimensions()
	# A book that comes back from a saved room or a peer has its own place (set_page): the server's does
	# not override it. Only one spawned fresh looks for a bookmark.
	var fresh := _pending_page.is_empty()
	_consume_pending_page()
	print("[PDFBook] Streaming from %s: %s (%d pages, %d leaves)" % [server, path, _page_count, _leaf_count])
	if fresh:
		_fetch_bookmark(remote, generation)


## Ask the server where this book was left (switch on, host or offline) and keep it as the bookmark. The book
## is already on the table: this only decides where its first opening lands.
func _fetch_bookmark(remote: RefCounted, generation: int) -> void:
	var page: int = await ProgressSync.book_resume_page(remote)
	if generation != _epub_generation or _remote != remote or page < 0:
		return
	# Already opened while the answer was coming: leave the reader where they are.
	if _state != BookState.CLOSED and not (is_right_to_left() and _state == BookState.LAST_PAGE and _current_leaf == maxi(_leaf_count - 1, 0)):
		return
	_bookmark_page = page
	print("[PDFBook] bookmark at page %d of %d from %s" % [page + 1, remote.page_total, remote.server_name()])


## The leaf the bookmark lies on (and the bookmark is spent), or -1 with none.
func _take_bookmark_leaf() -> int:
	if _bookmark_page < 0:
		return -1
	var index := _bookmark_page if not is_right_to_left() else _page_count - 1 - _bookmark_page
	_bookmark_page = -1
	return clampi(floori((index - 1) / 2.0), 0, maxi(_leaf_count - 1, 0))


## One page off the server: fetched to a file, decoded and finished on the pool like
## a CBZ page, and kept in the page cache, so the next time it comes from disk.
func _fetch_remote_page(page_index: int, content: int, src_index: int, cache_path: String,
		compress: bool, blocks_path: String, rtl: bool) -> void:
	var remote := _remote
	var tmp := "%s.%d.fetch" % [cache_path, randi()]
	var res: Dictionary = await remote.fetch_page(self, src_index, tmp)
	if remote != _remote or not is_inside_tree():
		DirAccess.remove_absolute(tmp)
		return
	if not res.ok:
		DirAccess.remove_absolute(tmp)
		_pending_renders.erase(page_index)
		push_warning("[PDFBook] %s page %d did not arrive: %s" % [remote.server_name(), src_index, remote.describe_error(res)])
		return
	_render_tasks.append(WorkerThreadPool.add_task(func():
		var img := KavitaClient.decode_image(FileAccess.get_file_as_bytes(tmp))
		DirAccess.remove_absolute(tmp)
		img = _crop_to_half(img, content)
		_fit_page(img)
		if img and not compress:
			_save_page_atomically(img, cache_path)
		var strip := _finish_page(img, content, compress, blocks_path, rtl)
		call_deferred("_on_page_rendered", page_index, img, strip)
	))


func _load_cbz(path: String) -> void:
	_format = _Format.CBZ
	_cbz_path = path

	var reader := ZIPReader.new()
	var err := reader.open(path)
	if err != OK:
		push_error("[PDFBook] Failed to open CBZ: %s (err %d)" % [path, err])
		_fail_or_retry(path, "Could not open\n%s" % path.get_file())
		return

	# Filter entries to supported image types, sort naturally
	var IMAGE_EXTS := ["jpg", "jpeg", "png", "webp", "bmp"]
	var entries: Array[String] = []
	for entry: String in reader.get_files():
		if entry.get_extension().to_lower() in IMAGE_EXTS:
			entries.append(entry)
	entries.sort_custom(func(a: String, b: String) -> bool:
		return a.naturalnocasecmp_to(b) < 0
	)
	reader.close()

	if entries.is_empty():
		push_warning("[PDFBook] CBZ has no image entries: %s" % path)
		_show_load_failure("Manual is empty")
		return

	_cbz_entries = entries
	_page_count = entries.size()

	# Decode the first image to get page dimensions
	var first_img := _decode_cbz_page(0)
	if first_img:
		_page_width = first_img.get_width()
		_page_height = first_img.get_height()
	else:
		_page_width = 1.0
		_page_height = 1.0

	# Half-page mode: each source image yields two book pages of half the width.
	if half_page_mode:
		_page_count *= 2
		_page_width /= 2.0

	_apply_reading_direction()

	if _page_height > 0:
		_base_width = _export_height * (_page_width / _page_height)
	else:
		_base_width = _export_height * 0.65
	_base_height = _export_height

	_cache_dir = "user://pdf_cache/" + path.md5_text() + _cache_suffix()
	DirAccess.make_dir_recursive_absolute(_cache_dir)

	_start_closed()
	_apply_dimensions()
	_consume_pending_page()

	print("[PDFBook] Loaded CBZ: %s (%d pages, %d leaves, %.2f x %.2f m)" % [
		path, _page_count, _leaf_count, _book_width, book_height])


## Decode a CBZ page image by index. Opens and closes its own ZIPReader (thread-safe).
func _decode_cbz_page(page_index: int) -> Image:
	if page_index < 0 or page_index >= _cbz_entries.size():
		return null
	var reader := ZIPReader.new()
	if reader.open(_cbz_path) != OK:
		return null
	var data := reader.read_file(_cbz_entries[page_index])
	reader.close()
	if data.is_empty():
		return null
	var img := Image.new()
	var ext := _cbz_entries[page_index].get_extension().to_lower()
	var decode_err: Error
	if ext == "png":
		decode_err = img.load_png_from_buffer(data)
	elif ext == "webp":
		decode_err = img.load_webp_from_buffer(data)
	elif ext == "bmp":
		decode_err = img.load_bmp_from_buffer(data)
	else:  # jpg / jpeg
		decode_err = img.load_jpg_from_buffer(data)
	if decode_err != OK:
		return null
	return img


## Recompute the scaled dimensions and rebuild every size-dependent piece
## (meshes, collision, spine, labels) while keeping the current page/state.
func _apply_dimensions() -> void:
	if _page_count == 0:
		return
	# The plain paper between the covers of a book not read yet (the scene's
	# UnreadBlock: without it the two boards stood apart with nothing between
	# them, seen through from every edge) gives way to the real page stacks.
	var unread := get_node_or_null("UnreadBlock")
	if unread != null:
		remove_child(unread)
		unread.queue_free()
	# Resizing rebuilds every mesh, so a page in someone's hand has to go first.
	_abort_grab()
	_clear_flights()
	_book_width = _base_width * size_scale
	book_height = _base_height * size_scale
	_configure_meshes()
	_rebuild_highlight_overlays()
	_despawn_active_leaf()
	_set_state(_state)
	if _net_status_label:
		_net_status_label.position = Vector3(0, book_height * 0.8 + 0.05, 0)
	dimensions_changed.emit()


## One page's size in metres (width, height), as the book stands now.
func page_size() -> Vector2:
	return Vector2(_book_width, book_height)


## What the desktop hand shows when this book is caught (DesktopPickup._catch): the face a reader sees, in the
## book's own space, as {center, width, height, normal, up}. The book stands upright in its own frame (the front
## cover faces +Z, the top edge +Y, the spine at x = 0), so the face is the cover alone while it is shut (the
## block lies to the right of the spine), the whole spread open, and the back cover on the last page.
## {} before it has loaded. Read off the sizes, not the meshes: a page in flight must not move the hold.
func desktop_hold_face() -> Dictionary:
	if _page_count == 0 or _book_width <= 0.0:
		return {}
	var spine := _spine_width()
	var stack_x := _book_width * 0.5 + spine * 0.5
	var centre_x := 0.0
	var width := 2.0 * _book_width + spine
	match _state:
		BookState.CLOSED:
			centre_x = stack_x
			width = _book_width
		BookState.LAST_PAGE:
			centre_x = -stack_x
			width = _book_width
	return {"center": Vector3(centre_x, 0.0, 0.0), "width": width, "height": book_height,
		"normal": Vector3.BACK, "up": Vector3.UP}


## Changes whenever desktop_hold_face() would: the state (shut / open / last page) and the size. The hand asks
## every tick, so it is cheap, and refits the hold when this moves (a book opened in the hand fills the view).
func desktop_hold_stamp() -> int:
	var dims := int(roundf(_book_width * 1000.0)) * 1000 + int(roundf(book_height * 1000.0))
	return hash([int(_state), int(roundf(size_scale * 1000.0)), _page_count > 0, dims])


## The spine's width, scaled with the book like everything else on it.
func _spine_width() -> float:
	return SPINE_WIDTH * size_scale


# ── Page state (persistence + multiplayer sync) ──────────────────────────────

## Jump directly to a spread with no turn animation. Safe to call before the
## book has loaded — the target page is stashed and applied after load.
func is_right_to_left() -> bool:
	return reading_direction == ReadingDirection.RIGHT_TO_LEFT


## Once a load knows how many pages there are: the leaves, and a right-to-left
## book's even count (a blank back cover for an odd one).
func _apply_reading_direction() -> void:
	_content_count = _page_count
	if is_right_to_left() and _page_count % 2 == 1:
		_page_count += 1
	_leaf_count = ceili(_page_count / 2.0)
	if is_right_to_left():
		print("[PDFBook] right to left: %d content pages on %d book pages" % [_content_count, _page_count])


## The content page a book page shows, or -1 for the blank one.
func _content_index(page_index: int) -> int:
	if not is_right_to_left():
		return page_index
	var c := _page_count - 1 - page_index
	return c if c >= 0 and c < _content_count else -1


## Shut, as a freshly loaded book lies: on its front cover, or a right-to-left
## book on its back, which is where its cover (the content's first page) is.
func _start_closed() -> void:
	if is_right_to_left():
		_current_leaf = maxi(_leaf_count - 1, 0)
		_state = BookState.LAST_PAGE
	else:
		_current_leaf = 0
		_state = BookState.CLOSED


func set_page(state: int, leaf: int) -> void:
	if _page_count == 0:
		_pending_page = {"state": state, "leaf": leaf}
		return
	# A page change arriving from the host (or a restore) while somebody is
	# mid-drag must not delete the leaf out of their hand. Hold it and apply on
	# release — _pending_page already means exactly "apply this once we can".
	if _grab_dir != 0:
		_pending_page = {"state": state, "leaf": leaf}
		return
	_clear_flights()
	if _animate_page_step(state, leaf):
		return
	_despawn_active_leaf()
	_current_leaf = clampi(leaf, 0, maxi(_leaf_count - 1, 0))
	_set_state(clampi(state, BookState.CLOSED, BookState.LAST_PAGE) as BookState)


## When another player turns a single page, play it as a real turn rather than
## teleporting the spread. Only remote events qualify — a scene restore or a
## size change jumps an arbitrary distance and should just snap.
##
## The fold itself is never streamed: it is 28 bytes at 20 Hz, but it would add
## a third continuous channel to a system that deliberately has two, and a
## client lerping toward a sampled copy of someone else's hand jitter looks
## worse than a clean local animation.
func _animate_page_step(state: int, leaf: int) -> bool:
	if not NetworkManager.is_active() or not NetworkManager.is_event_applying():
		return false
	if _active_leaf != null or not is_inside_tree():
		return false
	var target_state := clampi(state, BookState.CLOSED, BookState.LAST_PAGE)
	var target_leaf := clampi(leaf, 0, maxi(_leaf_count - 1, 0))
	var dir := _step_direction(target_state, target_leaf)
	if dir == 0:
		return false
	return _play_turn(dir, {"state": target_state, "leaf": target_leaf}, REMOTE_TURN_TIME)


## Turn one page with no hand on it: lift the leaf at its fore edge and spring
## it over to the far stack. `target` is the spread to land on (a replayed turn);
## empty means step locally and report it, as a hand-made turn does.
func _play_turn(dir: int, target: Dictionary, duration: float) -> bool:
	if not _spawn_leaf(dir):
		return false
	_grab_dir = dir
	_animate_target = target
	_fold_origin = Vector2(float(dir) * (_book_width * 0.5 + 0.01), 0.0)
	_fold_normal = Vector2(float(dir), 0.0)
	_curl_radius = CURL_MAX * 0.5
	_curl_taper = CURL_TAPER
	_push_fold(1.0)
	_settle_leaf(true, duration, true)
	return true


## Q / E pressed faster than a page turns: every press launches its own sheet,
## so several are in the air at once, fanning over like a riffled book.
##
## The page steps the moment a sheet LIFTS, not when it lands, so the next press
## turns the page after it: the block it leaves shows the page uncovered, as it
## should. The block it lands on must not: there the spread would show the last
## sheet's page before the first had arrived. _flight_shown holds that side on
## the page it showed, and each sheet as it lands hands it its own back.
##
## Only a page between two open spreads flies. Every sheet is the same roll the
## single turn springs a page through, from the fore edge to the gutter.
var _flights: Array[Dictionary] = []
## Per side (0 left, 1 right): the page a block keeps showing while sheets are
## landing on it, or -1 to show the spread.
var _flight_shown: Array[int] = [-1, -1]


func _launch_flight(dir: int) -> bool:
	if _state != BookState.OPEN or _flights.size() >= MAX_FLIGHTS:
		return false
	if not _flights.is_empty() and int(_flights[0]["dir"]) != dir:
		return false
	# Only spread to spread: from the last open spread forward, or the first one
	# back, is a cover.
	if dir > 0 and _current_leaf + 1 >= _leaf_count - 1:
		return false
	if dir < 0 and _current_leaf - 1 < 0:
		return false
	var plan := _leaf_plan(dir)
	if plan.is_empty() or plan.get("hide") != null or plan.get("hide_block") != null:
		return false

	var land := 0 if dir > 0 else 1
	if _flight_shown[land] < 0:
		_flight_shown[land] = _current_leaf * 2 + 1 if dir > 0 else (_current_leaf + 1) * 2
	var front := int(plan["front"])
	var back := int(plan["back"])
	var leaf := _new_leaf(dir, front, back)
	# Where it lands is the block as it stands, before this page is added to it,
	# which is what the single turn measures as well.
	var to_z := _page_plane_z(-dir) - CURL_CLOSED * 2.0 + LEAF_LIFT
	var from_z := leaf.position.z
	# Taken off the top of this side's fan where it floats, as a held turn is.
	var own_peel := _flop.pop_fan_leaf(dir)
	var flight := {"leaf": leaf, "dir": dir, "front": front, "back": back, "own_peel": own_peel}
	_flights.append(flight)
	if dir > 0:
		turn_page_forward()
	else:
		turn_page_backward()
	_seat_flights()
	_push_flop(true)

	var from_origin := Vector2(float(dir) * (_book_width * 0.5 + 0.01), 0.0)
	var to_origin := Vector2(-float(dir) * (_book_width * 0.5 + _spine_width() * 0.5), 0.0)
	var normal := Vector2(float(dir), 0.0)
	var from_radius := CURL_MAX * 0.5
	_push_fold_into(leaf, 1.0, from_origin, normal, from_radius, CURL_TAPER, 0.0)
	if _sfx:
		_sfx.play_riffle(1.15)
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(leaf):
				return
			leaf.position.z = _descent(from_z, to_z, t)
			_seat_flights()
			_push_fold_into(leaf, 1.0, from_origin.lerp(to_origin, t), normal,
				lerpf(from_radius, CURL_CLOSED, t), lerpf(CURL_TAPER, 0.0, t), 0.0),
		0.0, 1.0, KEY_TURN_TIME)
	tween.tween_callback(func() -> void: _land_flight(flight))
	flight["tween"] = tween
	return true


func _land_flight(flight: Dictionary) -> void:
	var at := _flights.find(flight)
	if at < 0:
		return
	_flights.remove_at(at)
	var leaf := flight["leaf"] as MeshInstance3D
	if is_instance_valid(leaf):
		leaf.queue_free()
	var land := 0 if int(flight["dir"]) > 0 else 1
	var rested := _flop.fan_delta(-int(flight["dir"]), 0)
	# Sheets land in the order they lifted: the next one still in the air is
	# coming down on this one.
	_flight_shown[land] = int(flight["back"]) if not _flights.is_empty() else -1
	_seat_flights()
	if _sfx:
		_sfx.play_settle()
	if _state == BookState.OPEN:
		_update_spread_textures()
	_rest_on_fan(-int(flight["dir"]), rested)


## A page has landed on `dir`'s half where it rested on the top loose leaf, and
## the spread has just been dealt with it as that half's top page: it becomes
## the top leaf at `peel`, and the leaves under it each go one deeper as they
## were. Dealt a page over with the springs left alone, every leaf in view
## changed its picture where it hung.
func _rest_on_fan(dir: int, peel: float) -> void:
	if not _flop.rest_on_fan or _state != BookState.OPEN or _flop.fan_count(dir) == 0:
		return
	var dropped_peel := _flop.push_fan_leaf(dir, peel)
	if peel > FAN_SHOW:
		print("[PDFBook] landed page rests on the %s fan, %.1f deg up; the leaf nearest the block (%.1f deg) settles into it"
			% ["right" if dir > 0 else "left", rad_to_deg(peel), rad_to_deg(dropped_peel)])
	_push_flop(true)
	if dropped_peel > FAN_HIDE:
		_settle_fan_leaf(dir, dropped_peel)


## The page a half's fan leaf `k` carries face up, or the page under the fan
## (the block's) for k = the fan's count. Indexed as _update_spread_textures is.
func _fan_page(dir: int, k: int) -> int:
	if dir > 0:
		var base := _flight_shown[1] if _flight_shown[1] >= 0 else (_current_leaf + 1) * 2
		return base + 2 * k
	var base_left := _flight_shown[0] if _flight_shown[0] >= 0 else _current_leaf * 2 + 1
	return base_left - 2 * k


## The leaf a landing page pushed out of `dir`'s fan lies down on the block over
## FAN_SETTLE_TIME, from `from` (how far up it hung), instead of vanishing into it.
## By then the block under it carries the same page, so it simply becomes the top
## of the block.
func _settle_fan_leaf(dir: int, from: float) -> void:
	var i := 1 if dir > 0 else 0
	var leaf := _fan_settle[i] as MeshInstance3D
	if leaf == null:
		return
	var old := _fan_settle_tween[i] as Tween
	if old and old.is_valid():
		old.kill()
	var n := _flop.fan_count(dir)
	var page := _fan_page(dir, n)
	if page < 0 or page >= _page_count:
		return
	var mat := leaf.get_surface_override_material(0) as ShaderMaterial
	_set_fan_faces(mat, page, page + dir)
	# Just under the deepest leaf still in the fan.
	var deepest := (_fan_leaves[i] as Array)[n - 1] as MeshInstance3D
	leaf.position = deepest.position - Vector3(0.0, 0.0, FAN_LIFT * 0.5)
	# Physics interpolation is on: placed from wherever it last was (the book's
	# origin, the first time), it was drawn for a frame half-way to the spine,
	# standing up between the halves.
	if is_inside_tree():
		leaf.reset_physics_interpolation()
	mat.set_shader_parameter("gutter_dive", _gutter_dive_for(_page_plane_z(dir)))
	mat.set_shader_parameter("flop_origin_z", leaf.position.z)
	_fan_settle_peel[i] = from
	_pose_settle_leaf(dir)
	leaf.visible = true
	_update_spread_textures()
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(t: float) -> void:
			_fan_settle_peel[i] = from * (1.0 - t)
			_pose_settle_leaf(dir),
		0.0, 1.0, FAN_SETTLE_TIME)
	tween.tween_callback(func() -> void:
		_fan_settle_peel[i] = 0.0
		leaf.visible = false
		# Flat on the block now, the same page: hand it over.
		if _state == BookState.OPEN:
			_update_spread_textures())
	_fan_settle_tween[i] = tween


## Whether a leaf pushed out of this side's fan (0 left, 1 right) is still lying
## down onto its block.
func _settling(i: int) -> bool:
	var leaf := _fan_settle[i] as MeshInstance3D
	return leaf != null and leaf.visible


## Bend the settling leaf to where it has got to, on its half as it hangs now.
func _pose_settle_leaf(dir: int) -> void:
	var i := 1 if dir > 0 else 0
	var leaf := _fan_settle[i] as MeshInstance3D
	if leaf == null:
		return
	if _state != BookState.OPEN:
		leaf.visible = false
		return
	var mat := leaf.get_surface_override_material(0) as ShaderMaterial
	mat.set_shader_parameter("flop_own", _flop.fan_params_at(dir, _fan_settle_peel[i]))
	mat.set_shader_parameter("flop_far", _flop.params(-dir))
	mat.set_shader_parameter("stack_own", _flop.params(dir))
	mat.set_shader_parameter("stack_far", _flop.params(-dir))


## Height of a leaf rolled over from rest, `t` through the roll (eased, 0..1).
##
## Where it lands is BELOW the page it lands on by two closed crease radii (the
## finished roll lifts the flipped half by that much), so it is also below the
## block it lifts from — and lerped straight there with an ease-out, most of the
## drop came in the first frames, while most of the sheet was still lying flat on
## that block: the turning page sank through the page under it as it lifted. It
## stays up until the fold has crossed the gutter (halfway through the roll),
## then comes down. A landing ABOVE where it lifted from may rise at once.
static func _descent(from_z: float, to_z: float, t: float) -> float:
	return maxf(lerpf(from_z, to_z, t), lerpf(from_z, to_z, smoothstep(0.5, 1.0, t)))


## Every page dives into the binding to ONE valley (_valley_z), and that valley
## is set by both blocks' thicknesses, so every page a sheet steps moves it. A
## sheet that kept the dive it lifted with ended its gutter edge where the old
## valley was, and when the valley rose it passed UNDER the page it lay on there
## (a sliver of the next page showed beside the spine as it lifted). Each sheet
## dives to the valley as it stands, LEAF_LIFT above it as the single turn's
## leaf is, and an older sheet a gap higher again, since it lies on the newer.
## From where the sheet IS, every frame of its flight: it comes down onto the far
## block (_descent) while the strip between the gutter and the fold still lies
## on the near one, and a dive set from where it lifted took that strip down too.
func _seat_flights() -> void:
	var n := _flights.size()
	if n == 0:
		return
	var valley := _valley_z()
	for i in n:
		var flight: Dictionary = _flights[i]
		var mat := (flight["leaf"] as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		var binding := valley + LEAF_LIFT + float(n - 1 - i) * LEAF_Z_GAP
		var leaf := flight["leaf"] as MeshInstance3D
		mat.set_shader_parameter("gutter_dive", maxf(leaf.position.z - binding, 0.0))


## Drop every sheet in the air: the page has already stepped, so the spread
## left behind is the right one.
func _clear_flights() -> void:
	if _flights.is_empty():
		return
	for flight: Dictionary in _flights:
		var tween := flight.get("tween") as Tween
		if tween and tween.is_valid():
			tween.kill()
		var leaf := flight["leaf"] as MeshInstance3D
		if is_instance_valid(leaf):
			leaf.queue_free()
	_flights.clear()
	_flight_shown = [-1, -1]
	if _state == BookState.OPEN and _page_count > 0:
		_update_spread_textures()


## +1 / -1 if the requested spread is exactly one page either side of the
## current one, 0 for anything further.
func _step_direction(target_state: int, target_leaf: int) -> int:
	match _state:
		BookState.CLOSED:
			if target_state == BookState.OPEN and target_leaf == 0:
				return 1
			if target_state == BookState.LAST_PAGE and _leaf_count <= 1:
				return 1
		BookState.OPEN:
			if target_state == BookState.OPEN:
				if target_leaf == _current_leaf + 1:
					return 1
				if target_leaf == _current_leaf - 1:
					return -1
			elif target_state == BookState.LAST_PAGE and _current_leaf >= _leaf_count - 2:
				return 1
			elif target_state == BookState.CLOSED and _current_leaf == 0:
				return -1
		BookState.LAST_PAGE:
			if target_state == BookState.OPEN and target_leaf == _leaf_count - 2:
				return -1
	return 0


func net_get_page() -> Dictionary:
	return {"state": int(_state), "leaf": _current_leaf}


func _consume_pending_page() -> void:
	if _pending_page.is_empty():
		return
	var p := _pending_page
	_pending_page = {}
	set_page(int(p.get("state", 0)), int(p.get("leaf", 0)))


## Broadcast the page we landed on so other players' copies follow along.
func _report_page() -> void:
	if NetworkManager.is_active() and not NetworkManager.is_event_applying():
		NetworkManager.report_event(NetEvents.Event.EV_BOOK_PAGE,
			{"book": self, "state": int(_state), "leaf": _current_leaf})
	_report_progress()


## The furthest content page the open spread shows (0-based), or -1 when none: the book
## page indices of a spread are the same ones _update_spread_textures draws.
func visible_content_page() -> int:
	var shown: Array[int] = []
	match _state:
		BookState.CLOSED:
			shown = [0]
		BookState.LAST_PAGE:
			shown = [_page_count - 1]
		_:
			shown = [_current_leaf * 2 + 1, _current_leaf * 2 + 2]
	var best := -1
	for idx: int in shown:
		if idx >= 0 and idx < _page_count:
			best = maxi(best, _content_index(idx))
	return best


## Tell the book's own server (Kavita, Komga) where the reader is. A turn the reader made,
## nothing applied from the wire or a restore (those never reach _report_page), and a book
## put back shut is not "page 1". A downloaded copy has no server to tell.
func _report_progress() -> void:
	if _remote == null or _state == BookState.CLOSED:
		return
	var page := visible_content_page()
	if page >= 0:
		ProgressSync.book_page(_remote, page)


# ── Async page texture loading ────────────────────────────────────────────────

## Get a page texture if cached, otherwise return placeholder and start background render.
func _get_page_texture(page_index: int) -> ImageTexture:
	if page_index < 0 or page_index >= _page_count:
		return null

	if _texture_cache.has(page_index):
		return _texture_cache[page_index]

	# Not in memory: hand it to the pool and show the placeholder until it
	# lands. Reading the disk cache HERE looked free — no render needed — and
	# was the single most expensive thing a page turn did: load_from_file plus
	# an ImageTexture is 14 ms for a 1200x1600 page, against an 11 ms frame at
	# 90 Hz. A turn pulls in two of those and prefetches fifteen more, and the
	# cache dir outlives the app, so a book that had ever been read hitched for
	# ~30 ms on every turn and ~200 ms when it was reopened — while the FIRST
	# read of the same book, which has to go to the pool, was smooth.
	# DevTools/perf/page_turn_probe.gd measures both.
	_request_page_render(page_index)
	return _loading_texture


## Crop a source image to the half selected by a logical page index (half-page
## mode only; passthrough otherwise). Even logical pages = left half.
## One half of a two-page scan. Content reads a scan's halves in the book's own
## direction: the left half first, or in a right-to-left book (manga) the right
## half first, as its reader reads the spread.
func _crop_to_half(img: Image, page_index: int) -> Image:
	if not half_page_mode or img == null:
		return img
	@warning_ignore("integer_division")
	var half_w := img.get_width() / 2
	if half_w <= 0:
		return img
	var first := page_index % 2 == 0
	var x := 0 if first != is_right_to_left() else half_w
	return img.get_region(Rect2i(x, 0, half_w, img.get_height()))


## The page cache's folder under the book's: content is the same image either way
## round, but for half pages, whose halves a right-to-left book takes the other way.
func _cache_suffix() -> String:
	if not half_page_mode:
		return "/"
	return "_half_rtl/" if is_right_to_left() else "_half/"


## Queue a page for background rendering if not already pending.
## page_index is a LOGICAL book page: in half-page mode two logical pages map
## to the two halves of one source page.
func _request_page_render(page_index: int) -> void:
	if _pending_renders.has(page_index):
		return
	_pending_renders[page_index] = true
	# The content this book page shows: itself, or counted from the far end in a
	# right-to-left book. The cache is keyed by CONTENT, so turning a book round
	# renders nothing again.
	var content := _content_index(page_index)
	if content < 0:
		# The blank back cover of an odd right-to-left book: plain paper.
		call_deferred("_on_page_rendered", page_index, _blank_page(), null)
		return

	@warning_ignore("integer_division")
	var src_index := content / 2 if half_page_mode else content
	# Captured for the worker lambda so it never reaches back through `self`.
	var cache_dir := _cache_dir
	var cache_path := cache_dir + "page_%03d.png" % content
	var blocks_path := cache_dir + "page_%03d.etc2" % content
	var compress := compress_pages
	# The cover's bound edge, which the spine strip is taken from: its right in a
	# right-to-left book, where the cover is the back board.
	var rtl := is_right_to_left()

	# Compressed on an earlier run (mobile GPUs only): a read and an upload,
	# with no decode at all.
	if compress and FileAccess.file_exists(blocks_path):
		_render_tasks.append(WorkerThreadPool.add_task(func():
			var img := _load_page_blocks(blocks_path)
			var strip: Image = null
			if img == null:
				# Damaged, or another version's format: drop it, and the page is
				# rendered again the next time it is asked for.
				DirAccess.remove_absolute(blocks_path)
			elif content == 0:
				var plain := img.duplicate() as Image
				plain.clear_mipmaps()
				plain.decompress()
				strip = _spine_strip_from(plain, rtl)
			call_deferred("_on_page_rendered", page_index, img, strip)
		))
		return

	# Rendered on some earlier run: this is only a decode — but a full-size PNG
	# is ~11 ms of one, which is main-thread time a frame does not have. Same
	# pool, same landing, so the caller cannot tell the two apart.
	if FileAccess.file_exists(cache_path):
		_render_tasks.append(WorkerThreadPool.add_task(func():
			var img := Image.load_from_file(cache_path)
			# Rendered before MAX_PAGE_PX existed: shrink it, and keep the shrunk
			# copy so the next launch decodes the small one. Where pages are
			# compressed, the blocks file written below supersedes it instead.
			if _fit_page(img) and not compress:
				_save_page_atomically(img, cache_path)
			var strip := _finish_page(img, content, compress, blocks_path, rtl)
			call_deferred("_on_page_rendered", page_index, img, strip)
		))
		return

	if _format == _Format.EPUB:
		_render_epub_page(page_index, content, cache_path, compress, blocks_path, rtl)
		return

	if _format == _Format.REMOTE:
		if _remote == null:
			_pending_renders.erase(page_index)
			return
		_fetch_remote_page(page_index, content, src_index, cache_path, compress, blocks_path, rtl)
		return

	if _format == _Format.CBZ:
		_render_tasks.append(WorkerThreadPool.add_task(func():
			var img := _decode_cbz_page(src_index)
			img = _crop_to_half(img, content)
			_fit_page(img)
			if img and not compress:
				img.save_png(cache_path)
			var strip := _finish_page(img, content, compress, blocks_path, rtl)
			call_deferred("_on_page_rendered", page_index, img, strip)
		))
		return

	# PDF path
	if not _renderer or not _renderer.is_open():
		_pending_renders.erase(page_index)
		return
	var renderer_ref := _renderer
	var dpi := render_dpi
	var half := half_page_mode
	_render_tasks.append(WorkerThreadPool.add_task(func():
		_render_mutex.lock()
		var img: Image = null
		if renderer_ref and renderer_ref.is_open():
			img = renderer_ref.render_page(src_index,
				_fit_dpi(renderer_ref.get_page_size(src_index), dpi, half))
		_render_mutex.unlock()
		img = _crop_to_half(img, content)
		if img and not compress:
			img.save_png(cache_path)
		var strip := _finish_page(img, content, compress, blocks_path, rtl)
		call_deferred("_on_page_rendered", page_index, img, strip)
	))


## An EPUB page not in the cache yet. A picture is decoded on the pool, as a CBZ
## page is; text can only be drawn on the main thread (a viewport), and what
## follows it, the cache file and the compression, goes to the pool. Either way
## the page is cached, so the next read is a pool decode.
func _render_epub_page(page_index: int, content: int, cache_path: String, compress: bool,
		blocks_path: String, rtl: bool) -> void:
	var provider := _epub_provider
	if not is_instance_valid(provider):
		_pending_renders.erase(page_index)
		return
	var generation := _epub_generation
	var img: Image = null
	if not provider.is_text(content):
		var page: Dictionary = provider.pages[content]
		var epub: RefCounted = provider.package
		var cover_image: Image = provider.cover
		_render_tasks.append(WorkerThreadPool.add_task(func():
			var pic: Image = EPUB_PROVIDER.picture_of(page, epub, cover_image)
			_fit_page(pic)
			if pic and not compress:
				_save_page_atomically(pic, cache_path)
			var strip := _finish_page(pic, content, compress, blocks_path, rtl)
			call_deferred("_on_page_rendered", page_index, pic, strip)
		))
		return
	img = await provider.render_text(content)
	if generation != _epub_generation or not is_inside_tree():
		return
	if img == null:
		_pending_renders.erase(page_index)
		return
	_render_tasks.append(WorkerThreadPool.add_task(func():
		_fit_page(img)
		if not compress:
			_save_page_atomically(img, cache_path)
		var strip := _finish_page(img, content, compress, blocks_path, rtl)
		call_deferred("_on_page_rendered", page_index, img, strip)
	))


## Plain paper at the page's shape, for the blank back cover of an odd
## right-to-left book.
func _blank_page() -> Image:
	var w := 256
	var h := clampi(roundi(w * _page_height / maxf(_page_width, 1e-3)), 16, 1024)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.94, 0.9))
	return img


## Longest side, in pixels, of one page's texture. render_dpi is right for an
## ordinary page — letter at 150 dpi is 1275 x 1650, A4 1240 x 1754 — and never
## reaches this. A scan stored at its paper size does: the Ocarina of Time
## manual's pages are 15.5 x 22.5 in, 2325 x 3375 at 150 dpi, 30 MiB of RGBA8
## apiece. A room of five such books prefetched 2.6 GiB of them at boot on a
## Quest 3, decoding and uploading through the loading screen with the headset
## down to 350 MB free.
const MAX_PAGE_PX := 2048


## The dpi that renders a page of `size_pts` (PDF points) no larger than
## MAX_PAGE_PX on its long side, or `dpi` when that already fits. In half-page
## mode a book page is half the source page's width.
static func _fit_dpi(size_pts: Vector2, dpi: int, half: bool) -> int:
	var long_pts := maxf(size_pts.x * (0.5 if half else 1.0), size_pts.y)
	if long_pts <= 0.0:
		return dpi
	return mini(dpi, maxi(1, floori(MAX_PAGE_PX * 72.0 / long_pts)))


## Shrink `img` in place to fit MAX_PAGE_PX. True if it had to.
static func _fit_page(img: Image) -> bool:
	if img == null or img.is_empty():
		return false
	var long_px := maxi(img.get_width(), img.get_height())
	if long_px <= MAX_PAGE_PX:
		return false
	var s := float(MAX_PAGE_PX) / float(long_px)
	img.resize(maxi(1, roundi(img.get_width() * s)), maxi(1, roundi(img.get_height() * s)),
		Image.INTERPOLATE_CUBIC)
	return true


## Several copies of one book share a cache directory, so a reader must never
## see a half-written PNG: write beside it, then rename over.
static func _save_page_atomically(img: Image, path: String) -> void:
	var tmp := "%s.%x.tmp" % [path, randi()]
	if img.save_png(tmp) == OK:
		DirAccess.rename_absolute(tmp, path)
	else:
		DirAccess.remove_absolute(tmp)


## A mobile GPU reads ETC2 natively, so a page there is compressed on the worker:
## 1.4 MiB for a 1411 x 2048 page against 11 MiB of RGBA8, plus a third again for
## mipmaps, which the page shaders sample (filter_linear_mipmap) and which pages
## never had, so small or distant text aliased. The upload is what a Quest turn
## spends its frame on (6-7.5 ms for an uncompressed 1200 x 1600 page), and it
## scales with the bytes. The blocks are cached beside the PNGs as
## page_NNN.etc2, so a page read before is a file read and an upload, with no
## decode. Desktop keeps RGBA8: its GPUs do not take ETC2, and it has the memory.
##
## Measured on the manual pages (desktop encode, etcpak): ~30 ms a page, PSNR
## 34-37 dB; flat pale areas show faint 4x4 blocks where a scan already had
## JPEG blocks. ASTC 4x4 was cleaner but 1-2 s a page to encode.
static var compress_pages: bool = _can_compress_pages()


## Godot registers its texture ENCODERS in editor builds only; an export template
## gets the decoders. RetroXR's Quest engine registers the ETC2 one on Android
## too (docs/patches/godot-4.7.2/godot-4.7.2-etc2-encoder-android.patch). Asked rather than assumed:
## on a stock engine compress() fails, and a page converted for it but left
## uncompressed (RGB8, with mipmaps) is bigger than the page it replaced.
static func _can_compress_pages() -> bool:
	if not (OS.has_feature("mobile") and RenderingServer.has_os_feature("etc2")):
		return false
	return Image.create(4, 4, false, Image.FORMAT_RGB8).compress(Image.COMPRESS_ETC2) == OK

const _BLOCKS_MAGIC := 0x47505852  # "RXPG"
const _BLOCKS_VERSION := 1


## Worker side, once a page image is final: compress it for a mobile GPU and
## cache the blocks. Returns the cover's spine strip (page 0), taken first,
## because a compressed image cannot be read pixel by pixel.
static func _finish_page(img: Image, page_index: int, compress: bool, blocks_path: String,
		rtl := false) -> Image:
	if not compress or img == null or img.is_empty():
		return null
	var strip := _spine_strip_from(img, rtl) if page_index == 0 else null
	# Pages are opaque, and ETC2 RGB is half the size of ETC2 RGBA.
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	if img.compress(Image.COMPRESS_ETC2, Image.COMPRESS_SOURCE_SRGB) == OK:
		_save_page_blocks(img, blocks_path)
	return strip


## The blocks exactly as the GPU takes them, behind a small header. Written
## beside the target and renamed over it: copies of one book share the cache.
static func _save_page_blocks(img: Image, path: String) -> void:
	if not img.is_compressed():
		return
	var tmp := "%s.%x.tmp" % [path, randi()]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	var data := img.get_data()
	f.store_32(_BLOCKS_MAGIC)
	f.store_32(_BLOCKS_VERSION)
	f.store_32(img.get_width())
	f.store_32(img.get_height())
	f.store_32(img.get_format())
	f.store_8(1 if img.has_mipmaps() else 0)
	f.store_32(data.size())
	f.store_buffer(data)
	f.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)


## null for anything that is not a whole blocks file of this version.
static func _load_page_blocks(path: String) -> Image:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 25:
		return null
	if f.get_32() != _BLOCKS_MAGIC or f.get_32() != _BLOCKS_VERSION:
		return null
	var w := f.get_32()
	var h := f.get_32()
	var fmt := f.get_32()
	var mips := f.get_8() == 1
	var size := f.get_32()
	var fits := w > 0 and h > 0 and w <= MAX_PAGE_PX + 4 and h <= MAX_PAGE_PX + 4
	if fmt != Image.FORMAT_ETC2_RGB8 or not fits or size != f.get_length() - f.get_position():
		return null
	var data := f.get_buffer(size)
	if data.size() != size:
		return null
	var img := Image.create_from_data(w, h, mips, fmt, data)
	return null if img.is_empty() else img


## Hand finished render tasks back to the pool. `block` waits for the running
## ones too: their lambdas call back into this book, so it cannot go first.
func _reap_render_tasks(block: bool = false) -> void:
	var running: Array[int] = []
	for id: int in _render_tasks:
		if block or WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
		else:
			running.append(id)
	_render_tasks = running


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# A book despawned with a turn still waiting to be sent: it goes now.
		if _remote != null and is_instance_valid(ProgressSync):
			ProgressSync.book_flush(_remote)
		_reap_render_tasks(true)


## Called on main thread when a background page render completes. `strip` is
## the cover's spine strip where pages arrive compressed (see _finish_page).
func _on_page_rendered(page_index: int, img: Image, strip: Image = null) -> void:
	_reap_render_tasks()
	if strip != null:
		_cover_strip_image = strip
	if not img:
		_pending_renders.erase(page_index)
		return
	# NOT uploaded here. A prefetch window is fifteen pages and they can all
	# finish in the same frame, so the uploads are spent a few per frame in
	# _drain_uploads(). The page stays PENDING until its texture exists, which
	# is what lets anyone (a suite's _drain_renders included) read an empty
	# _pending_renders as "everything asked for is in the cache".
	_upload_queue.append([page_index, img])


## An ImageTexture is a VRAM upload, and unlike the decode it cannot leave the
## main thread. Measured on a 1200x1600 page: 3 ms on desktop, but **6-7.5 ms on
## a Quest 3**, against an 11.1 ms frame — so two of them in one frame drops it
## outright there, and the headset takes one at a time. Two pages enter the
## window per turn, so this is a couple of frames' work either way.
const UPLOADS_PER_FRAME_DESKTOP := 2
const UPLOADS_PER_FRAME_QUEST := 1


func _uploads_per_frame() -> int:
	return UPLOADS_PER_FRAME_DESKTOP if QualityManager.is_desktop() else UPLOADS_PER_FRAME_QUEST


func _drain_uploads() -> void:
	if _upload_queue.is_empty():
		return
	var centre := _current_leaf * 2 + 1
	for _i in mini(_uploads_per_frame(), _upload_queue.size()):
		# Nearest the open spread first: a prefetch burst must never leave the
		# two pages being read queued behind a dozen the reader cannot see.
		var best := 0
		for k in range(1, _upload_queue.size()):
			if absi(int(_upload_queue[k][0]) - centre) < absi(int(_upload_queue[best][0]) - centre):
				best = k
		var entry: Array = _upload_queue[best]
		_upload_queue.remove_at(best)
		var page_index: int = entry[0]
		_pending_renders.erase(page_index)
		# The book can have been reloaded, or have shrunk, while this was in
		# flight — the cache is keyed by a page this book may no longer have.
		if page_index < _page_count:
			_texture_cache[page_index] = ImageTexture.create_from_image(entry[1] as Image)
	_refresh_visible_textures()


## Re-apply textures to currently visible meshes (after async render completes).
func _refresh_visible_textures() -> void:
	match _state:
		BookState.CLOSED:
			_update_cover_texture()
			_update_back_cover_texture()
		BookState.OPEN:
			_update_cover_texture()
			_update_back_cover_texture()
			_update_spread_textures()
		BookState.LAST_PAGE:
			_update_cover_texture()
			_update_back_cover_texture()


## Unload textures that are far from the current spread to save VRAM.
func _trim_texture_cache() -> void:
	var window := _page_window()
	var keep_min := window.x
	var keep_max := window.y
	# Always keep cover and back cover — and the pages printed INSIDE them, which
	# the covers' inner faces show.
	var to_remove: Array[int] = []
	for key: int in _texture_cache:
		if key <= 1 or key >= _page_count - 2:
			continue
		if key < keep_min or key > keep_max:
			to_remove.append(key)
	for key: int in to_remove:
		_texture_cache.erase(key)


# ── Mesh configuration ────────────────────────────────────────────────────────

## Configure mesh sizes and create unique materials for each mesh.
func _configure_meshes() -> void:
	var half_w := _book_width / 2.0
	var spine_half := _spine_width() / 2.0
	# Stack center X: pages start at the outer edge of the spine
	var stack_x := half_w + spine_half

	# Duplicate the collision shape too — the tscn sub-resource is SHARED across
	# all book instances, so without this every _update_collision_shape() call
	# resized every book's collision box (visible as "collision off to one side"
	# whenever multiple books of different sizes/states existed, e.g. after a
	# scene restore).
	var col_shape := $CollisionShape3D as CollisionShape3D
	if col_shape and col_shape.shape:
		col_shape.shape = col_shape.shape.duplicate()
	var pointer_shape := $PointerArea/CollisionShape3D as CollisionShape3D
	if pointer_shape and pointer_shape.shape:
		pointer_shape.shape = pointer_shape.shape.duplicate()

	# Duplicate all shared meshes before resizing so instances don't affect each other
	if _cover_mesh.mesh:
		_cover_mesh.mesh = _cover_mesh.mesh.duplicate()
	if _back_cover_mesh.mesh:
		_back_cover_mesh.mesh = _back_cover_mesh.mesh.duplicate()
	if _left_stack_top.mesh:
		_left_stack_top.mesh = _left_stack_top.mesh.duplicate()
	if _right_stack_top.mesh:
		_right_stack_top.mesh = _right_stack_top.mesh.duplicate()
	if _left_stack.mesh:
		_left_stack.mesh = _left_stack.mesh.duplicate()
	if _right_stack.mesh:
		_right_stack.mesh = _right_stack.mesh.duplicate()

	_set_mesh_size(_cover_mesh, _book_width, book_height)
	_set_mesh_size(_back_cover_mesh, _book_width, book_height)
	_set_mesh_size(_left_stack_top, _book_width, book_height)
	_set_mesh_size(_right_stack_top, _book_width, book_height)

	# Stack box sizes and positions — offset outward so they don't overlap the spine
	if _left_stack.mesh is BoxMesh:
		(_left_stack.mesh as BoxMesh).size = Vector3(_book_width, book_height, STACK_BASE_DEPTH)
	if _right_stack.mesh is BoxMesh:
		(_right_stack.mesh as BoxMesh).size = Vector3(_book_width, book_height, STACK_BASE_DEPTH)
	# A box has corner vertices only, and corners cannot curve. The block has to
	# hang from the binding along with the sheet on top of it, so it gets the
	# same columns across the page that the sheet has.
	var block_cols := (SPREAD_SUBDIV_DESKTOP if QualityManager.is_desktop() else SPREAD_SUBDIV_QUEST).x
	for stack: MeshInstance3D in [_left_stack, _right_stack]:
		if stack.mesh is BoxMesh:
			(stack.mesh as BoxMesh).subdivide_width = block_cols
	_left_stack.position = Vector3(-stack_x, 0, 0)
	_right_stack.position = Vector3(stack_x, 0, 0)

	# Spine initial setup: full closed-book depth, centered at Z=0
	var total_thick := maxf(_leaf_count * LEAF_THICKNESS, LEAF_THICKNESS * 2)
	if _spine_mesh and _spine_mesh.mesh is BoxMesh:
		_spine_mesh.mesh = _spine_mesh.mesh.duplicate()
		(_spine_mesh.mesh as BoxMesh).size = Vector3(_spine_width(), book_height, total_thick)
	_ensure_spine_material()
	_set_spine_closed(total_thick)

	# Hint label positions — just outside the full book width
	_next_label.position = Vector3(stack_x + half_w + HINT_LABEL_OFFSET, 0, 0)
	_prev_label.position = Vector3(-(stack_x + half_w + HINT_LABEL_OFFSET), 0, 0)

	# Collision shape will be sized per-state in _update_collision_shape()

	# Per-instance materials: textures must not bleed between meshes, and each
	# page surface carries its own size / spine_sign / fold uniforms.
	_ensure_paper_material(_cover_mesh, true)
	_ensure_paper_material(_back_cover_mesh, true)
	_ensure_paper_material(_left_stack_top, false)
	_ensure_paper_material(_right_stack_top, false)
	for top: MeshInstance3D in [_left_stack_top, _right_stack_top]:
		(top.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("stack_layer", STACK_BLOCK_TOP)
		(top.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("spine_density", SPINE_DENSITY_REST)
	_ensure_edge_material(_left_stack, _current_leaf + 1)
	_ensure_edge_material(_right_stack, _leaf_count - _current_leaf - 1)
	_build_fan()


func _set_mesh_size(mesh_node: MeshInstance3D, w: float, h: float) -> void:
	if not mesh_node:
		return
	# QuadMesh derives from PlaneMesh, so both carry the subdivision properties.
	var mesh := mesh_node.mesh as PlaneMesh
	if mesh == null:
		return
	mesh.size = Vector2(w, h)
	var subdiv := SPREAD_SUBDIV_DESKTOP if QualityManager.is_desktop() else SPREAD_SUBDIV_QUEST
	mesh.subdivide_width = subdiv.x
	mesh.subdivide_depth = subdiv.y
	_set_paper_aabb(mesh_node, w, h)


## Cover the worst-case curl envelope: a folded page reaches ~2 curl radii off
## the plane and can lay itself across the far half of the book.
func _set_paper_aabb(mesh_node: MeshInstance3D, w: float, h: float) -> void:
	var m := PAPER_AABB_MARGIN
	mesh_node.custom_aabb = AABB(
		Vector3(-w - m, -h * 0.5 - m, -w - m),
		Vector3(w * 2.0 + m * 2.0, h + m * 2.0, (w + m) * 2.0))


## Tiling paper-fibre texture, built once and shared by every book: RG hold the
## fibre gradient, B a slow roughness variation. Paper fibres are long and thin,
## so the field is blurred much wider across X than Y before differencing.
static var _grain_texture: ImageTexture = null

static func _paper_grain() -> ImageTexture:
	if _grain_texture != null:
		return _grain_texture
	const N := 128
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x9E3779B9
	var field := PackedFloat32Array()
	field.resize(N * N)
	for i in N * N:
		field[i] = rng.randf()

	# Separable box blur, wrapping so the texture tiles: 9 wide on X, 3 on Y.
	var pass_x := PackedFloat32Array()
	pass_x.resize(N * N)
	for y in N:
		for x in N:
			var acc := 0.0
			for k in range(-4, 5):
				acc += field[y * N + ((x + k + N) % N)]
			pass_x[y * N + x] = acc / 9.0
	var blur := PackedFloat32Array()
	blur.resize(N * N)
	for y in N:
		for x in N:
			var acc := 0.0
			for k in range(-1, 2):
				acc += pass_x[((y + k + N) % N) * N + x]
			blur[y * N + x] = acc / 3.0

	var img := Image.create(N, N, true, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var dx := blur[y * N + ((x + 1) % N)] - blur[y * N + ((x - 1 + N) % N)]
			var dy := blur[((y + 1) % N) * N + x] - blur[((y - 1 + N) % N) * N + x]
			img.set_pixel(x, y, Color(
				clampf(0.5 + dx * 4.0, 0.0, 1.0),
				clampf(0.5 + dy * 4.0, 0.0, 1.0),
				blur[y * N + x]))
	img.generate_mipmaps()
	_grain_texture = ImageTexture.create_from_image(img)
	return _grain_texture


## Give a page surface its own ShaderMaterial running paper.gdshader, and push
## the size-dependent uniforms into it. Covers are stiffer and opaque: no bow,
## no gutter dive, no light bleeding through.
func _ensure_paper_material(mesh_node: MeshInstance3D, is_cover: bool) -> ShaderMaterial:
	if not mesh_node:
		return null
	var mat := mesh_node.get_surface_override_material(0) as ShaderMaterial
	if mat == null or mat.shader != PAPER_SHADER:
		mat = ShaderMaterial.new()
		mat.shader = PAPER_SHADER
		mesh_node.set_surface_override_material(0, mat)
	mat.set_shader_parameter("page_size", Vector2(_book_width, book_height))
	mat.set_shader_parameter("grain_texture", _paper_grain())
	if is_cover:
		mat.set_shader_parameter("gutter_dive", 0.0)
		mat.set_shader_parameter("bow_amount", 0.0)
		mat.set_shader_parameter("fore_droop", 0.0)
		mat.set_shader_parameter("edge_curl", 0.0)
		mat.set_shader_parameter("gutter_ao", 0.25)
		mat.set_shader_parameter("backlight_amount", 0.0)
	else:
		mat.set_shader_parameter("bow_amount", REST_BOW)
		mat.set_shader_parameter("fore_droop", REST_DROOP)
		mat.set_shader_parameter("edge_curl", REST_EDGE_CURL)
		mat.set_shader_parameter("gutter_falloff", REST_GUTTER_FALLOFF)
	_apply_finish_to(mat, is_cover)
	return mat


## Surface properties of the chosen stock. Coating fills the paper's fibre and
## evens out the surface, so gloss means smoother and more opaque as well as
## shinier — turning roughness down on its own just makes matte paper look wet.
## Covers are one step glossier than the pages inside them, as they are in print.
func _apply_finish_to(mat: ShaderMaterial, is_cover: bool) -> void:
	var rough := 0.82
	var spec := 0.18
	var fibre := 0.25
	var rough_var := 0.06
	var backlight := 0.22
	match paper_finish:
		PaperFinish.SATIN:
			rough = 0.52
			spec = 0.35
			fibre = 0.14
			rough_var = 0.04
			backlight = 0.16
		PaperFinish.GLOSS:
			# A tight lobe, not a bright one. Varnish is still a dielectric, so
			# pushing SPECULAR up instead of roughness down just spread the
			# highlight into a sheet of glare across the whole spread and made
			# the page unreadable.
			rough = 0.20
			spec = 0.28
			fibre = 0.05
			rough_var = 0.015
			backlight = 0.09
	if is_cover:
		rough = maxf(rough - 0.1, 0.12)
		spec = minf(spec + 0.1, 1.0)
		fibre *= 0.5
		backlight = 0.0
	mat.set_shader_parameter("roughness", rough)
	mat.set_shader_parameter("sheen", spec)
	mat.set_shader_parameter("fibre_strength", fibre)
	mat.set_shader_parameter("roughness_variation", rough_var)
	if not is_cover:
		mat.set_shader_parameter("backlight_amount", backlight)


## Re-push the stock onto every page surface after a live finish change.
func _apply_paper_finish() -> void:
	for pair: Array in [[_cover_mesh, true], [_back_cover_mesh, true],
			[_left_stack_top, false], [_right_stack_top, false]]:
		var mat := (pair[0] as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		if mat:
			_apply_finish_to(mat, bool(pair[1]))
	if _active_leaf:
		var leaf_mat := _active_leaf.get_surface_override_material(0) as ShaderMaterial
		if leaf_mat:
			_apply_finish_to(leaf_mat, false)
	for side: Array in _fan_leaves:
		for leaf: MeshInstance3D in side:
			var fan_mat := leaf.get_surface_override_material(0) as ShaderMaterial
			if fan_mat:
				_apply_finish_to(fan_mat, false)


## Fore-edge material for a page stack. leaf_count drives the stripe pitch, and
## the box is authored at STACK_BASE_DEPTH before the book scales it on Z.
func _ensure_edge_material(mesh_node: MeshInstance3D, leaves: int) -> void:
	if not mesh_node:
		return
	var mat := mesh_node.get_surface_override_material(0) as ShaderMaterial
	if mat == null or mat.shader != EDGE_SHADER:
		mat = ShaderMaterial.new()
		mat.shader = EDGE_SHADER
		mesh_node.set_surface_override_material(0, mat)
	mat.set_shader_parameter("stack_depth", STACK_BASE_DEPTH)
	mat.set_shader_parameter("leaf_count", float(maxi(leaves, 1)))
	# Flat by default; only an OPEN spread digs a gutter, and _update_gutter_depth
	# runs after this on that path. Without the reset a book closed after being
	# open kept the dive and its block sagged under a flat cover.
	mat.set_shader_parameter("gutter_dive", 0.0)
	mat.set_shader_parameter("gutter_ao", 0.0)
	mat.set_shader_parameter("fore_droop", 0.0)
	mat.set_shader_parameter("edge_curl", 0.0)


## Which way u runs on this page: the gutter is at book-local x = 0, so work out
## which of the mesh's own local X directions points at it. The covers flip 180
## degrees about Y between states, so this cannot be a constant per node.
func _page_spine_sign(mesh_node: MeshInstance3D) -> float:
	if not mesh_node or not is_inside_tree():
		return 1.0
	var xf := global_transform.affine_inverse() * mesh_node.global_transform
	if is_zero_approx(xf.origin.x):
		return 1.0
	var to_gutter: Vector3 = xf.basis.inverse() * Vector3(-signf(xf.origin.x), 0.0, 0.0)
	if is_zero_approx(to_gutter.x):
		return 1.0
	return -signf(to_gutter.x)


## Refresh spine_sign on every page surface. Called after any state change that
## moves or rotates a page.
func _update_page_frames() -> void:
	for mesh_node: MeshInstance3D in [_cover_mesh, _back_cover_mesh, _left_stack_top, _right_stack_top]:
		var mat := mesh_node.get_surface_override_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("spine_sign", _page_spine_sign(mesh_node))


## Apply a texture to a MeshInstance3D's material albedo.
func _apply_texture(mesh_node: MeshInstance3D, tex: Texture2D) -> void:
	if not mesh_node or not tex:
		return
	var mat := mesh_node.get_active_material(0)
	if mat is StandardMaterial3D:
		(mat as StandardMaterial3D).albedo_color = Color.WHITE
		(mat as StandardMaterial3D).albedo_texture = tex
	elif mat is ShaderMaterial:
		(mat as ShaderMaterial).set_shader_parameter("front_texture", tex)


## Apply a texture to the back face of a double-sided page shader.
func _apply_back_texture(mesh_node: MeshInstance3D, tex: Texture2D) -> void:
	if not mesh_node or not tex:
		return
	var mat := mesh_node.get_active_material(0)
	if mat is ShaderMaterial:
		(mat as ShaderMaterial).set_shader_parameter("back_texture", tex)


# ── State management ──────────────────────────────────────────────────────────

func _set_state(new_state: BookState) -> void:
	_state = new_state
	var half_w := _book_width / 2.0
	var stack_x := half_w + _spine_width() / 2.0
	var total_thick := maxf(_leaf_count * LEAF_THICKNESS, LEAF_THICKNESS * 2)

	match new_state:
		BookState.CLOSED:
			_cover_mesh.visible = true
			_cover_mesh.position = Vector3(stack_x, 0, total_thick / 2.0 + COVER_GAP)
			_cover_mesh.rotation_degrees = Vector3.ZERO
			_back_cover_mesh.visible = true
			_back_cover_mesh.position = Vector3(stack_x, 0, -(total_thick / 2.0 + COVER_GAP))
			_back_cover_mesh.rotation_degrees = Vector3(0, 180, 0)
			_right_stack.visible = true
			_right_stack.position = Vector3(stack_x, 0, 0)
			_right_stack.scale.z = total_thick / STACK_BASE_DEPTH
			_right_stack_top.visible = false
			_left_stack.visible = false
			_set_spine_closed(total_thick)
			_ensure_edge_material(_right_stack, _leaf_count)
			_update_cover_texture()
			_update_back_cover_texture()
			_prefetch_nearby_pages()
			_update_collision_shape()

		BookState.OPEN:
			_cover_mesh.visible = true
			_cover_mesh.rotation_degrees = Vector3(0, 180, 0)
			_back_cover_mesh.visible = true
			_back_cover_mesh.rotation_degrees = Vector3(0, 180, 0)
			_left_stack.visible = true
			_left_stack.position = Vector3(-stack_x, 0, 0)
			_left_stack_top.visible = true
			_right_stack.visible = true
			_right_stack.position = Vector3(stack_x, 0, 0)
			_right_stack_top.visible = true
			_update_cover_texture()
			_update_back_cover_texture()
			_update_spread_textures()
			_update_stack_thickness()
			_prefetch_nearby_pages()
			_update_collision_shape()

		BookState.LAST_PAGE:
			_back_cover_mesh.visible = true
			_back_cover_mesh.position = Vector3(-stack_x, 0, total_thick / 2.0 + COVER_GAP)
			_back_cover_mesh.rotation_degrees = Vector3.ZERO
			_cover_mesh.visible = true
			_cover_mesh.position = Vector3(-stack_x, 0, -(total_thick / 2.0 + COVER_GAP))
			_cover_mesh.rotation_degrees = Vector3(0, 180, 0)
			_left_stack.visible = true
			_left_stack.position = Vector3(-stack_x, 0, 0)
			_left_stack.scale.z = total_thick / STACK_BASE_DEPTH
			_left_stack_top.visible = false
			_right_stack.visible = false
			_set_spine_closed(total_thick)
			_ensure_edge_material(_left_stack, _leaf_count)
			_update_cover_texture()
			_update_back_cover_texture()
			_prefetch_nearby_pages()
			_update_collision_shape()

	_update_page_frames()
	_layout_page_grabs()
	_refresh_flop()


## A book whose file will not open keeps every authored default in the scene:
## navy covers, both page stacks hidden, and a collision box centred on the
## SPINE — a whole page-width of it hanging in empty air beside the one quad you
## can actually see, which is what a failed manual feels like in the hand.
## _apply_dimensions() bails on `_page_count == 0` so nothing downstream ever
## runs, and the only outward sign was a push_error nobody in a headset can
## read. Say so, and be no bigger than what is drawn.
## How many more goes a file that exists but will not open gets.
const LOAD_RETRIES := 4

var _retry_path := ""
var _load_retries := 0


## A manual still being WRITTEN opens as a truncated file and fails —
## `scraped_manual_path()` only asks whether the file exists, and a scrape a
## second from finishing looks exactly like one that finished. Nothing ever
## looked again: `pdf_path` is already that path, so re-assigning it is a no-op
## and the book stayed a navy slab for the rest of its life. Reproduced by
## truncating a good PDF to 55% (`DevTools/vr/manual_probe.gd --file=`).
##
## Only worth retrying while the file is THERE: a path that does not exist is
## not going to finish arriving.
func _fail_or_retry(path: String, reason: String) -> void:
	if _retry_path != path:
		_retry_path = path
		_load_retries = 0
	if _load_retries < LOAD_RETRIES and FileAccess.file_exists(path) and is_inside_tree():
		_load_retries += 1
		# Back off: a big manual takes longer to finish arriving than a small one.
		get_tree().create_timer(float(_load_retries)).timeout.connect(func() -> void:
			if is_inside_tree() and _page_count == 0 and pdf_path == path:
				load_pdf(path))
		_show_load_failure("Opening" + char(8230))
		# Tried again in a moment: not failed yet.
		_load_failed = false
		return
	_show_load_failure(reason)


func _show_load_failure(reason: String) -> void:
	_load_failed = true
	_fit_collision_to_cover()
	net_set_download_status(reason)


## Body and pointer boxes sized to the one mesh a failed book still shows.
func _fit_collision_to_cover() -> void:
	var col_shape := $CollisionShape3D as CollisionShape3D
	if col_shape == null or not col_shape.shape is BoxShape3D:
		return
	# The .tscn sub-resource is SHARED by every book instance and a failed book
	# never reached the duplicate in _configure_meshes(), so resizing it here
	# would resize every other book in the room.
	col_shape.shape = col_shape.shape.duplicate()
	var quad: QuadMesh = _cover_mesh.mesh as QuadMesh if _cover_mesh else null
	var w: float = quad.size.x if quad else 0.18
	var h: float = quad.size.y if quad else 0.25
	var depth := LEAF_THICKNESS * 2.0 + COVER_GAP * 2.0
	(col_shape.shape as BoxShape3D).size = Vector3(w, h, depth)
	col_shape.position = _cover_mesh.position
	var pointer_shape := $PointerArea/CollisionShape3D as CollisionShape3D
	if pointer_shape and pointer_shape.shape is BoxShape3D:
		pointer_shape.shape = pointer_shape.shape.duplicate()
		(pointer_shape.shape as BoxShape3D).size = Vector3(w, h, depth)
		pointer_shape.position = col_shape.position


## Update the CollisionShape3D so the grab/highlight area matches the visible book.
func _update_collision_shape() -> void:
	var col_shape := $CollisionShape3D as CollisionShape3D
	if not col_shape or not col_shape.shape is BoxShape3D:
		return
	var half_w := _book_width / 2.0
	# The depth as drawn, not padded: the desktop pointer hits this body, and a
	# 4 cm floor had it answering 2 cm off both faces of a 3 mm manual.
	var span := _drawn_z_span()
	var depth := span.y - span.x
	var mid_z := (span.x + span.y) * 0.5
	match _state:
		BookState.CLOSED:
			# Only the right stack + spine + cover is visible
			(col_shape.shape as BoxShape3D).size = Vector3(_book_width + _spine_width(), book_height, depth)
			col_shape.position = Vector3(half_w, 0, mid_z)
		BookState.OPEN:
			# Both page stacks visible, spanning the full open width
			(col_shape.shape as BoxShape3D).size = Vector3(_book_width * 2.0 + _spine_width(), book_height, depth)
			col_shape.position = Vector3(0, 0, mid_z)
		BookState.LAST_PAGE:
			# Only the left stack + spine + back cover is visible
			(col_shape.shape as BoxShape3D).size = Vector3(_book_width + _spine_width(), book_height, depth)
			col_shape.position = Vector3(-half_w, 0, mid_z)
	# The pointer target IS the outline, with no margin: padded out 2 cm a side
	# it lit the book with the ray in the air beside it. Left at its authored
	# size it was an open spread centred on the spine whatever the state.
	var pointer_shape := $PointerArea/CollisionShape3D as CollisionShape3D
	if pointer_shape and pointer_shape.shape is BoxShape3D:
		(pointer_shape.shape as BoxShape3D).size = (col_shape.shape as BoxShape3D).size
		pointer_shape.position = col_shape.position
	_size_page_grab_shapes()


## Bottom (x) and top (y) of the book as drawn, in book-local Z. Shut, the two
## covers; open, the back cover of the deeper block to the higher of the two
## pages — each block hangs from Z=0 by its own thickness.
func _drawn_z_span() -> Vector2:
	if _state != BookState.OPEN:
		var half := maxf(_leaf_count * LEAF_THICKNESS, LEAF_THICKNESS * 2) * 0.5 + COVER_GAP
		return Vector2(-half, half)
	var thick := maxf(_side_thickness(1), _side_thickness(-1))
	return Vector2(-(thick * 0.5 + COVER_GAP), thick * 0.5 + LEAF_Z_GAP)


## Closed book: the spine is the outward binding, flush with the two covers.
## The covers are zero-thickness quads sitting at +/-(total_thick/2 + COVER_GAP),
## so that — not COVER_THICKNESS, which double-counted them and left the spine
## standing proud of the cover as a visible lip — is the span to match.
func _set_spine_closed(total_thick: float) -> void:
	if _spine_mesh and _spine_mesh.mesh is BoxMesh:
		(_spine_mesh.mesh as BoxMesh).size.z = total_thick + COVER_GAP * 2.0 + ZFIGHT_MARGIN
	_spine_rest_z = 0.0
	_spine_node.position.z = _spine_rest_z + _flop.sag()
	# A shut book's block does not droop (_ensure_edge_material), so neither may
	# the covers either side of it.
	_set_cover_droop(0.0)
	var mat := _spine_mesh.get_surface_override_material(0) as ShaderMaterial
	if mat:
		mat.set_shader_parameter("gutter_shade", 0.0)
		mat.set_shader_parameter("spine_depth", total_thick + COVER_GAP * 2.0)


## Sit a spread page on top of its stack, undoing the stack's Z scale.
##
## The page quad is a CHILD of the stack box, and the box is scaled on Z to
## match its leaf count — so the page inherited that scale. Harmless while the
## page was flat, but paper.gdshader displaces along Z, so a 1.65 mm gutter dive
## rendered as 0.9 mm on a half-scaled stack and the normals skewed with it.
func _seat_stack_top(stack: MeshInstance3D, top: MeshInstance3D, thick: float) -> void:
	if stack == null or top == null:
		return
	var sz := maxf(stack.scale.z, 1e-4)
	top.scale.z = 1.0 / sz
	top.position.z = (thick * 0.5 + LEAF_Z_GAP) / sz


## Z that both pages converge to at the binding.
##
## This has to be ONE depth shared by both sides. Diving each page by a fraction
## of its own stack looks right in isolation but the two halves of an open book
## are rarely the same thickness: at leaf 8 of 55 the right stack is 46 leaves
## and the left is 9, so the right page's binding edge finished BELOW the left
## page's and the turning page visibly slid underneath the one it was leaving.
func _valley_z() -> float:
	var shallow := minf(_page_plane_z(1), _page_plane_z(-1))
	var deepest := maxf(_page_plane_z(1), _page_plane_z(-1))
	var floor_z := -maxf(_side_thickness(1), _side_thickness(-1)) * 0.25
	var valley := maxf(floor_z, deepest - GUTTER_DIVE_MAX)
	# Never below the underside of the THINNER block. Halfway through a book the
	# two halves are wildly different thicknesses — nine leaves against forty-six
	# at leaf 8 — and a valley set from the thick side put the thin side's page
	# below its own block, so the page passed through it and the block's flat top
	# face showed beside the spine.
	var thinnest := minf(_side_thickness(1), _side_thickness(-1))
	valley = maxf(valley, -thinnest * 0.5)
	# The shallower page still has to dive a little, or its gutter edge would be
	# pushed up instead of down. The margin has to scale with the book: a
	# 4-leaf game manual is 0.4 mm thick all in, so a flat 0.5 mm ZFIGHT_MARGIN
	# drove the valley deeper than the entire book and dug a trough through its
	# own back cover.
	return minf(valley, shallow - minf(ZFIGHT_MARGIN, thinnest * 0.25))


## How far a page sitting at plane_z has to fall to reach the binding.
func _gutter_dive_for(plane_z: float) -> float:
	return maxf(plane_z - _valley_z(), 0.0)


## Push the per-side valley depth into the two spread page materials. Each side
## starts at a different height, so each dives by a different amount — to the
## same place.
func _update_gutter_depth() -> void:
	for dir: int in [1, -1]:
		var dive := _gutter_dive_for(_page_plane_z(dir))
		var top := _right_stack_top if dir > 0 else _left_stack_top
		var mat := top.get_surface_override_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("gutter_dive", dive)
		# The block underneath curves into the binding too, or its flat top face
		# stands proud of the diving top page and shows as a pale strip beside
		# the spine with the page apparently passing through it.
		var stack := _right_stack if dir > 0 else _left_stack
		var edge := stack.get_surface_override_material(0) as ShaderMaterial
		if edge:
			edge.set_shader_parameter("page_size", Vector2(_book_width, book_height))
			edge.set_shader_parameter("spine_sign", _page_spine_sign(top))
			edge.set_shader_parameter("gutter_dive", dive)
			edge.set_shader_parameter("z_scale", stack.scale.z)
			edge.set_shader_parameter("gutter_ao", 0.8)
			# Same rest shape as the sheet on top, or the block pokes through it
			# — at the gutter if it ignores the dive, at the fore edge if it
			# ignores the droop.
			edge.set_shader_parameter("gutter_falloff", REST_GUTTER_FALLOFF)
			edge.set_shader_parameter("bow_amount", REST_BOW)
			edge.set_shader_parameter("fore_droop", REST_DROOP)
			edge.set_shader_parameter("edge_curl", REST_EDGE_CURL)
	_set_cover_droop(REST_DROOP)
	_seat_flights()


## The covers sag at the fore edge exactly as far as the block lying on them does.
##
## The block takes the sheet's fore-edge droop (1.5 mm) and the covers were left
## flat, a millimetre under it — so over the outer fifth of each half the block's
## cream underside hung THROUGH its cover. From the front it cannot be seen; from
## behind it was a white band down the fore edge of both covers, in every open
## pose. Only the droop: a cover neither bows off its block nor dives into the
## gutter.
func _set_cover_droop(amount: float) -> void:
	for cover: MeshInstance3D in [_cover_mesh, _back_cover_mesh]:
		var mat := cover.get_surface_override_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("fore_droop", amount)


## The binding material. The cover's own inner edge is wrapped around the spine
## so the book's spine matches its artwork instead of a fixed colour.
func _ensure_spine_material() -> void:
	if not _spine_mesh:
		return
	var mat := _spine_mesh.get_surface_override_material(0) as ShaderMaterial
	if mat == null or mat.shader != SPINE_SHADER:
		mat = ShaderMaterial.new()
		mat.shader = SPINE_SHADER
		_spine_mesh.set_surface_override_material(0, mat)
	mat.set_shader_parameter("spine_height", book_height)
	mat.set_shader_parameter("spine_width", _spine_width())


func _update_cover_texture() -> void:
	var tex := _get_page_texture(0)
	_apply_texture(_cover_mesh, tex)
	# The inside of a cover is printed: it is page 1. The sheet shader's back face
	# otherwise defaults to blank WHITE, which the block normally hides — but a
	# book that hangs, fans and is turned over shows its covers from angles a
	# rigid one never did.
	_apply_back_texture(_cover_mesh, _get_page_texture(1))
	if not is_right_to_left():
		_update_spine_strip(tex)


## Wrap the cover around the binding. Sampling the cover texture directly in the
## spine shader smeared one column of pixels down the whole spine; averaging a
## band of the cover's inner edge into a 1-pixel-wide strip keeps the colour
## banding that makes the spine match the artwork without the streaking.
func _update_spine_strip(tex: Texture2D) -> void:
	if _spine_mesh == null or tex == null or tex == _loading_texture or _spine_strip != null:
		return
	var mat := _spine_mesh.get_surface_override_material(0) as ShaderMaterial
	if mat == null:
		return
	# A compressed cover cannot be read per pixel; its worker took the strip
	# before compressing it.
	var strip := _cover_strip_image if compress_pages else _spine_strip_from(tex.get_image(), is_right_to_left())
	if strip == null:
		return
	_spine_strip = ImageTexture.create_from_image(strip)
	mat.set_shader_parameter("cover_texture", _spine_strip)
	mat.set_shader_parameter("has_cover", true)


## The cover's inner edge, a band of columns averaged into a 1-pixel strip.
static func _spine_strip_from(src: Image, right_edge := false) -> Image:
	if src == null or src.get_width() == 0:
		return null
	var rows := mini(src.get_height(), 256)
	@warning_ignore("integer_division")
	var band := maxi(1, src.get_width() / 32)
	var strip := Image.create(1, rows, false, Image.FORMAT_RGBA8)
	for y in rows:
		@warning_ignore("integer_division")
		var sy := y * src.get_height() / rows
		var acc := Color(0.0, 0.0, 0.0)
		for x in band:
			acc += src.get_pixel(src.get_width() - 1 - x if right_edge else x, sy)
		strip.set_pixel(0, y, acc / float(band))
	return strip


func _update_back_cover_texture() -> void:
	var tex := _get_page_texture(_page_count - 1)
	_apply_texture(_back_cover_mesh, tex)
	_apply_back_texture(_back_cover_mesh, _get_page_texture(_page_count - 2))
	# A right-to-left book's cover is this board.
	if is_right_to_left():
		_update_spine_strip(tex)


func _update_spread_textures() -> void:
	# Left page = back of current leaf (odd page index)
	var left_page_idx := _current_leaf * 2 + 1
	# Right page = front of next leaf (even page index)
	var right_page_idx := (_current_leaf + 1) * 2

	# Loose leaves that have peeled off a block carry the pages that were on top
	# of it, a leaf (two pages) each, and the block shows whatever is under the
	# last of them. With the fan shut this is the plain spread.
	# A block that sheets are still landing on keeps the page it showed, and so
	# does its fan: indexed from the stepped spread, its top leaf wore the page
	# still in the air.
	if _flight_shown[0] >= 0:
		left_page_idx = _flight_shown[0]
	if _flight_shown[1] >= 0:
		right_page_idx = _flight_shown[1]
	# The page being turned was the top of its side's fan: the leaves still up
	# there carry the pages after it.
	if _active_leaf != null and _turn_direction > 0:
		right_page_idx += 2
	elif _active_leaf != null and _turn_direction < 0:
		left_page_idx -= 2
	var left_fan: Array = _fan_leaves[0]
	for k in left_fan.size():
		var mat := (left_fan[k] as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		_set_fan_faces(mat, left_page_idx - 2 * k, left_page_idx - 2 * k - 1)
	var right_fan: Array = _fan_leaves[1]
	for k in right_fan.size():
		var mat := (right_fan[k] as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		_set_fan_faces(mat, right_page_idx + 2 * k, right_page_idx + 2 * k + 1)
	left_page_idx -= 2 * _fan_shown[0]
	right_page_idx += 2 * _fan_shown[1]
	# A leaf lying down onto the block is still over it: the block shows the page
	# UNDER that one until it is flat on it. It showed the settling leaf's own page
	# from the moment it began, so that page was in view twice, on the leaf in the
	# air and on the block beneath it.
	if _settling(0):
		left_page_idx -= 2
	if _settling(1):
		right_page_idx += 2
	for flight: Dictionary in _flights:
		var fmat := (flight["leaf"] as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		fmat.set_shader_parameter("front_texture", _get_page_texture(int(flight["front"])))
		fmat.set_shader_parameter("back_texture", _get_page_texture(int(flight["back"])))

	var left_tex := _get_page_texture(left_page_idx)
	_apply_texture(_left_stack_top, left_tex)
	var right_tex := _get_page_texture(right_page_idx) if right_page_idx < _page_count else null
	_apply_texture(_right_stack_top, right_tex)
	_relay_turning_leaf()

	_trim_texture_cache()


## The two pages a loose leaf carries: `up` faces the reader, `under` the block.
func _set_fan_faces(mat: ShaderMaterial, up: int, under: int) -> void:
	if mat == null:
		return
	var up_tex := _get_page_texture(up)
	if up_tex:
		mat.set_shader_parameter("front_texture", up_tex)
	var under_tex := _get_page_texture(under)
	if under_tex:
		mat.set_shader_parameter("back_texture", under_tex)


func _update_stack_thickness() -> void:
	var left_count := _current_leaf + 1
	var right_count := _leaf_count - _current_leaf - 1

	var left_thick := maxf(left_count * LEAF_THICKNESS, LEAF_THICKNESS)
	var right_thick := maxf(right_count * LEAF_THICKNESS, LEAF_THICKNESS)

	if _left_stack:
		_left_stack.scale.z = left_thick / STACK_BASE_DEPTH
		_ensure_edge_material(_left_stack, left_count)
		_seat_stack_top(_left_stack, _left_stack_top, left_thick)
	if _right_stack:
		_right_stack.scale.z = right_thick / STACK_BASE_DEPTH
		_ensure_edge_material(_right_stack, right_count)
		_seat_stack_top(_right_stack, _right_stack_top, right_thick)

	_update_gutter_depth()

	# Open book: the binding is the FLOOR of the gutter valley, not a wall
	# between the pages. Its top has to finish just below where the pages bottom
	# out — centred at Z=0 with the full book depth it stood proud of both
	# stacks as a bright slab down the middle of the spread.
	var max_thick := maxf(left_thick, right_thick)
	var valley_top := _valley_z() - ZFIGHT_MARGIN
	var spine_bottom := -(max_thick * 0.5 + COVER_GAP)
	var open_spine_depth := maxf(valley_top - spine_bottom, LEAF_THICKNESS * 4.0)
	if _spine_mesh and _spine_mesh.mesh is BoxMesh:
		(_spine_mesh.mesh as BoxMesh).size.z = open_spine_depth
	_spine_rest_z = spine_bottom + open_spine_depth * 0.5
	_spine_node.position.z = _spine_rest_z + _flop.sag()
	var spine_mat := _spine_mesh.get_surface_override_material(0) as ShaderMaterial
	if spine_mat:
		spine_mat.set_shader_parameter("gutter_shade", 1.0)
		spine_mat.set_shader_parameter("spine_depth", open_spine_depth)

	# Position covers just behind their respective stacks
	var half_w := _book_width / 2.0
	var stack_x := half_w + _spine_width() / 2.0
	_cover_mesh.position = Vector3(-stack_x, 0, -(left_thick / 2.0 + COVER_GAP))
	_back_cover_mesh.position = Vector3(stack_x, 0, -(right_thick / 2.0 + COVER_GAP))
	# A page moving across changes how heavy and how stiff each half is, and
	# where every surface sits relative to the gutter it hangs from.
	_refresh_flop()
	# ...and how deep the book is, which the body and pointer boxes follow.
	if _state == BookState.OPEN:
		_update_collision_shape()


# ── Page turning ──────────────────────────────────────────────────────────────

func turn_page_forward() -> void:
	if _is_turning:
		return

	var before := [_state, _current_leaf]
	match _state:
		BookState.CLOSED:
			_current_leaf = maxi(_take_bookmark_leaf(), 0)
			if _current_leaf >= _leaf_count - 1:
				_set_state(BookState.LAST_PAGE)
			else:
				_set_state(BookState.OPEN)
		BookState.OPEN:
			_current_leaf += 1
			if _current_leaf >= _leaf_count - 1:
				_set_state(BookState.LAST_PAGE)
			else:
				_update_spread_textures()
				_update_stack_thickness()
				_prefetch_nearby_pages()
		BookState.LAST_PAGE:
			pass
	if before != [_state, _current_leaf]:
		_report_page()


func turn_page_backward() -> void:
	if _is_turning:
		return

	var before := [_state, _current_leaf]
	match _state:
		BookState.LAST_PAGE:
			var marked := _take_bookmark_leaf()
			_current_leaf = marked if marked >= 0 else _leaf_count - 2
			if _current_leaf < 0:
				_set_state(BookState.CLOSED)
			elif _current_leaf >= _leaf_count - 1:
				_set_state(BookState.LAST_PAGE)
			else:
				_set_state(BookState.OPEN)
		BookState.OPEN:
			_current_leaf -= 1
			if _current_leaf < 0:
				_set_state(BookState.CLOSED)
			else:
				_update_spread_textures()
				_update_stack_thickness()
				_prefetch_nearby_pages()
		BookState.CLOSED:
			pass
	if before != [_state, _current_leaf]:
		_report_page()


# ── Active leaf: hand-driven fold ─────────────────────────────────────────────
#
# A page turn is one continuous deformation, not a rotation. The leaf wraps
# around a fold line whose position comes straight from where the hand is:
# the fold line is the perpendicular bisector of (grip point -> hand), pushed
# toward the spine by half the crease circumference so paper length is
# conserved. See paper.gdshader for the wrap itself.
#
# The classic Hong/Card/Chen cone model looks better but has no closed-form
# inverse — you cannot solve its apex/angle from a touch point — and tracking
# the hand exactly is the whole point here.


## Build the two grab zones. Their geometry depends on the loaded page size, so
## they are sized in _layout_page_grabs() rather than authored in the scene.
func _build_page_grabs() -> void:
	_grab_right = _make_page_grab(1)
	_grab_left = _make_page_grab(-1)


func _make_page_grab(dir: int) -> PageGrab:
	var zone := PageGrab.new()
	zone.name = "PageGrabRight" if dir > 0 else "PageGrabLeft"
	zone.direction = dir
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	zone.add_child(shape)
	add_child(zone)
	zone.drag_point = _page_drag_point
	zone.grab_begin.connect(_on_page_grab_begin)
	zone.grab_move.connect(_on_page_grab_move)
	zone.grab_end.connect(_on_page_grab_end)
	return zone


## Thickness of the page stack on one side of the book.
func _side_thickness(dir: int) -> float:
	if _state != BookState.OPEN:
		return maxf(_leaf_count * LEAF_THICKNESS, LEAF_THICKNESS * 2)
	var leaves := (_leaf_count - _current_leaf - 1) if dir > 0 else (_current_leaf + 1)
	return maxf(leaves * LEAF_THICKNESS, LEAF_THICKNESS)


## Z of the page surface on one side of the book, in book-local space.
func _page_plane_z(dir: int) -> float:
	var gap := LEAF_Z_GAP if _state == BookState.OPEN else COVER_GAP
	return _side_thickness(dir) * 0.5 + gap


func _layout_page_grabs() -> void:
	if _grab_right == null:
		return
	var half_x := _book_width * GRAB_BAND * 0.5
	var reach := Vector3(half_x, book_height * 0.5, 0.035)
	for pair: Array in [[_grab_right, 1.0], [_grab_left, -1.0]]:
		var zone: PageGrab = pair[0]
		var dir: float = pair[1]
		_seat_page_grab(zone, int(dir))
		zone.reach = reach
	_size_page_grab_shapes()
	_grab_right.set_enabled(not _pages_locked and _page_count > 0 and _state != BookState.LAST_PAGE)
	_grab_left.set_enabled(not _pages_locked and _page_count > 0 and _state != BookState.CLOSED)


## See _pages_locked.
func set_pages_locked(on: bool) -> void:
	if _pages_locked == on:
		return
	_pages_locked = on
	_layout_page_grabs()


func pages_locked() -> bool:
	return _pages_locked


## A zone's pointer box: the outer band of its page, from the page up to just
## over the top of the book. `reach` is the poke tip's volume and stays generous;
## sized from it, the box stood 3.5 cm off both faces and the ray turned pages
## from the air. It still has to be the FIRST thing the ray meets on its page:
## on the thinner half of an open book the other half's block stands higher, and
## the PointerArea (the book's whole outline) with it.
func _size_page_grab_shapes() -> void:
	if _grab_right == null:
		return
	var top := _drawn_z_span().y + PAGE_GRAB_LIFT
	for pair: Array in [[_grab_right, 1], [_grab_left, -1]]:
		var zone: PageGrab = pair[0]
		var plane := _page_plane_z(pair[1])
		var bottom := plane - PAGE_GRAB_LIFT
		var shape := zone.get_child(0) as CollisionShape3D
		(shape.shape as BoxShape3D).size = Vector3(_book_width * GRAB_BAND, book_height, top - bottom)
		# The zone itself sits ON its page (_seat_page_grab), so this is relative.
		shape.position = Vector3(0, 0, (top + bottom) * 0.5 - plane)


## Put a grab zone on its page — where the page actually is. Centred on the outer
## band, measured out from the gutter, then carried round the same bend as the
## half it belongs to: on a drooping book a zone left on the flat plane hangs in
## the air several centimetres above the fore edge it is meant to be.
func _seat_page_grab(zone: PageGrab, dir: int) -> void:
	var flat := Vector3(
		float(dir) * (_spine_width() * 0.5 + _book_width * (1.0 - GRAB_BAND * 0.5)),
		0.0,
		_page_plane_z(dir))
	zone.position = _flop.bend(flat)
	zone.rotation = Vector3(0.0, _flop.bend_rotation_y(flat), 0.0)


## How high over the page a pointer carries it: barely off the paper at the fore
## edges, and up over the gutter — a ray has no height of its own, and a page
## dragged flat across the book rolls tight where a hand would lift it over.
const POINTER_LIFT_EDGE := 0.012
const POINTER_LIFT_GUTTER := 0.07

## Where a pointer's ray puts the hand dragging a page (PageGrab.drag_point).
## The ray meets the plane of the pages; the height is an arch over the gutter.
## Worked out on the FLAT book and taken through the leaf's bend, so that the
## fold solver — which takes the hand back through that same bend — sees exactly
## the point chosen here, hanging book or not. Null while the ray misses the plane.
func _page_drag_point(origin: Vector3, toward: Vector3) -> Variant:
	var dir := _turn_direction if _turn_direction != 0 else 1
	var o := to_local(origin)
	var d := global_basis.inverse() * toward
	var plane := _page_plane_z(dir)
	if absf(d.z) < 1e-5:
		return null
	var along := (plane - o.z) / d.z
	if along <= 0.0:
		return null
	var at := o + d * along
	var reach := _book_width + _spine_width() * 0.5
	at.x = clampf(at.x, -reach - 0.05, reach + 0.05)
	at.y = clampf(at.y, -book_height * 0.6, book_height * 0.6)
	var over_gutter := smoothstep(0.0, 1.0, clampf(1.0 - absf(at.x) / reach, 0.0, 1.0))
	at.z = plane + lerpf(POINTER_LIFT_EDGE, POINTER_LIFT_GUTTER, over_gutter)
	return to_global(_flop.bend_over(at, dir))


## A world point as the turning leaf sees it on the FLAT page. The fold solver
## works in the leaf's own unbent frame, and the shader bends the result along
## with everything else afterwards, so the hand has to be taken back through the
## bend first or the gripped spot slides out from under it as the book droops.
##
## Through the LEAF's bend, which is continuous across the gutter, not a half's:
## a hand turning a page is carried over the spine well above the book, and
## there the two halves' bends do not meet (BookFlop.bend_over).
func _leaf_local(world_pos: Vector3, lift: float = 0.0) -> Vector3:
	var flat := _flop.unbend_over(to_local(world_pos), _turn_direction, lift, _active_leaf.position.z)
	return _active_leaf.to_local(to_global(flat))


## Which pages the turning leaf carries, and what shows through underneath.
## Returns {} when there is nothing to turn that way.
func _leaf_plan(dir: int) -> Dictionary:
	if dir > 0:
		match _state:
			BookState.CLOSED:
				return {"front": 0, "back": 1, "hide": _cover_mesh,
					"under": _right_stack_top, "under_page": 2}
			BookState.OPEN:
				var front := (_current_leaf + 1) * 2
				var under_page := (_current_leaf + 2) * 2
				# The LAST page: this leaf is the back cover (its underside is the
				# back cover's art), and nothing lies under a cover. Lift the back
				# cover mesh and its one-leaf block with it, as closing from
				# LAST_PAGE already does — left behind, the block stood there as a
				# blank white page for the length of the turn (a Quest, 2026-09-20).
				if under_page >= _page_count:
					return {"front": front, "back": front + 1, "hide": _back_cover_mesh,
						"hide_block": _right_stack, "under": _right_stack_top, "under_page": under_page}
				return {"front": front, "back": front + 1, "hide": null,
					"under": _right_stack_top, "under_page": under_page}
	else:
		match _state:
			BookState.LAST_PAGE:
				return {"front": _page_count - 1, "back": _page_count - 2, "hide": _back_cover_mesh,
					"under": _left_stack_top, "under_page": _page_count - 3}
			BookState.OPEN:
				var front := _current_leaf * 2 + 1
				var under_page := (_current_leaf - 1) * 2 + 1
				# The first page, turned back: the mirror image — this leaf is the
				# FRONT cover, so it takes the cover mesh and its block with it.
				if under_page < 0:
					return {"front": front, "back": front - 1, "hide": _cover_mesh,
						"hide_block": _left_stack, "under": _left_stack_top, "under_page": under_page}
				return {"front": front, "back": front - 1, "hide": null,
					"under": _left_stack_top, "under_page": under_page}
	return {}


func _spawn_leaf(dir: int) -> bool:
	var plan := _leaf_plan(dir)
	if plan.is_empty():
		return false
	_despawn_active_leaf()
	# The page being turned is the top of this side's fan. It is taken out of it
	# where it hangs and goes on turning from there; the leaves under it come up
	# a place as they hang. It used to shut the whole fan first, which laid every
	# leaf on that side flat and then turned a page off a flat block.
	var own_peel := 0.0
	if _flop.rest_on_fan:
		own_peel = _flop.pop_fan_leaf(dir)
	else:
		_flop.suppress_fan(dir, true)
		_sync_fan(dir)

	var back_idx := int(plan["back"])
	var leaf := _new_leaf(dir, int(plan["front"]), back_idx)
	leaf.name = "ActiveLeaf"
	_active_leaf = leaf
	_is_turning = true
	_turn_direction = dir
	_leaf_front_page = int(plan["front"])
	_leaf_back_page = back_idx
	_leaf_under = plan.get("under") as MeshInstance3D
	_leaf_under_page = int(plan["under_page"])
	_leaf_own_peel = own_peel
	# A cover is the leaf that takes a cover mesh with it (_leaf_plan's "hide").
	_leaf_rigid = hardback and plan.get("hide") != null
	if _leaf_rigid:
		print("[PDFBook] hardback cover turning %s on its hinge" % ("forward" if dir > 0 else "back"))
	_flop.set_turn_peel(dir, own_peel)
	if own_peel > FAN_SHOW:
		print("[PDFBook] page taken off the %s fan %.1f deg up; it turns from there"
			% ["right" if dir > 0 else "left", rad_to_deg(own_peel)])
	_push_flop(true)

	# Reveal what the turning page is uncovering.
	var hide_node := plan.get("hide") as MeshInstance3D
	if hide_node:
		hide_node.visible = false
	var hide_block := plan.get("hide_block") as MeshInstance3D
	if hide_block:
		hide_block.visible = false
	var under := plan.get("under") as MeshInstance3D
	var under_page := int(plan["under_page"])
	if under:
		if under_page >= 0 and under_page < _page_count:
			under.visible = true
			_apply_texture(under, _get_page_texture(under_page))
		else:
			# Nothing behind it — the stack's own cream top reads as blank paper.
			under.visible = false
	# Under the leaves of that side still up, too: laid as the plain page beyond
	# the leaf, the block showed the page on the top loose leaf over it.
	_relay_turning_leaf()
	return true


## A turning leaf on `dir`'s block, wearing `front` up and `back_idx` under, added
## to the leaf container. Nothing else is touched: the caller decides what it is.
func _new_leaf(dir: int, front: int, back_idx: int) -> MeshInstance3D:
	var leaf := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(_book_width, book_height)
	var subdiv := LEAF_SUBDIV_DESKTOP if QualityManager.is_desktop() else LEAF_SUBDIV_QUEST
	quad.subdivide_width = subdiv.x
	quad.subdivide_depth = subdiv.y
	leaf.mesh = quad
	_set_paper_aabb(leaf, _book_width, book_height)
	# The leaf deforms every frame; an inverted-hull outline copy would not.
	leaf.add_to_group("outline_exclude")

	var mat := ShaderMaterial.new()
	mat.shader = PAPER_SHADER
	mat.set_shader_parameter("page_size", Vector2(_book_width, book_height))
	mat.set_shader_parameter("spine_sign", float(dir))
	mat.set_shader_parameter("grain_texture", _paper_grain())
	_apply_finish_to(mat, false)
	mat.set_shader_parameter("gutter_dive", _gutter_dive_for(_page_plane_z(dir)))
	mat.set_shader_parameter("bow_amount", REST_BOW)
	mat.set_shader_parameter("fore_droop", REST_DROOP)
	mat.set_shader_parameter("edge_curl", REST_EDGE_CURL)
	mat.set_shader_parameter("gutter_falloff", REST_GUTTER_FALLOFF)
	mat.set_shader_parameter("curl_taper", CURL_TAPER)
	# Above everything on either half: it is the top of the pile it leaves and of
	# the one it lands on.
	mat.set_shader_parameter("stack_layer", STACK_TURNING)
	mat.set_shader_parameter("spine_density", SPINE_DENSITY_TURNING)
	mat.set_shader_parameter("front_texture", _get_page_texture(front))
	if back_idx >= 0 and back_idx < _page_count:
		mat.set_shader_parameter("back_texture", _get_page_texture(back_idx))
	leaf.set_surface_override_material(0, mat)

	var stack_x := _book_width / 2.0 + _spine_width() / 2.0
	leaf.position = Vector3(dir * stack_x, 0.0, _page_plane_z(dir) + LEAF_LIFT)
	_active_leaf_container.add_child(leaf)
	return leaf


## What the turn in progress is showing: the two faces of the leaf, and the
## sheet it uncovers (the block's top, carrying the page BEYOND the leaf).
var _leaf_front_page := -1
var _leaf_back_page := -1
var _leaf_under: MeshInstance3D = null
var _leaf_under_page := -1
## How far up its own block the page being turned was floating when it was taken.
var _leaf_own_peel := 0.0


## _update_spread_textures() lays the plain spread, and on the side being turned
## the spread's page IS the page on the leaf — so anything that refreshed mid-turn
## put the page being turned back on the sheet under it, and it flashed up as the
## next page until the turn finished (a Quest, 2026-09-20). _drain_uploads()
## refreshes every frame it lands a page, so a fast reader outrunning the
## prefetch hit it constantly. Put back what belongs under a page in mid-turn,
## and let the leaf pick up a page that was still rendering when it lifted —
## otherwise it wears the placeholder for the whole turn.
func _relay_turning_leaf() -> void:
	if _active_leaf == null:
		return
	var mat := _active_leaf.get_surface_override_material(0) as ShaderMaterial
	if mat:
		mat.set_shader_parameter("front_texture", _get_page_texture(_leaf_front_page))
		if _leaf_back_page >= 0 and _leaf_back_page < _page_count:
			mat.set_shader_parameter("back_texture", _get_page_texture(_leaf_back_page))
	if is_instance_valid(_leaf_under):
		# Under the leaves of this side that are still up, a leaf (two pages) each.
		var side := 1 if _turn_direction > 0 else 0
		var under := _leaf_under_page
		if under >= 0:
			under += _turn_direction * 2 * (_fan_shown[side] + (1 if _settling(side) else 0))
		if under >= 0 and under < _page_count:
			_leaf_under.visible = true
			_apply_texture(_leaf_under, _get_page_texture(under))
		else:
			_leaf_under.visible = false


func _despawn_active_leaf() -> void:
	if _leaf_tween and _leaf_tween.is_valid():
		_leaf_tween.kill()
	_leaf_tween = null
	if _active_leaf:
		_active_leaf.queue_free()
		_active_leaf = null
	_leaf_under = null
	_is_turning = false
	_turn_direction = 0
	_grab_dir = 0
	_leaf_lift = 0.0
	_grip_travel = 0.0
	_animate_target = {}
	_flop.suppress_fan(1, false)
	_flop.suppress_fan(-1, false)
	_flop.set_ride_extra(1, 0.0)
	_flop.set_ride_extra(-1, 0.0)
	_flop.set_turn_peel(1, 0.0)
	_flop.set_turn_peel(-1, 0.0)
	_leaf_own_peel = 0.0
	_leaf_rigid = false


## Push the current fold into the leaf's material.
func _push_fold(strength: float) -> void:
	_push_fold_into(_active_leaf, strength, _fold_origin, _fold_normal,
		_curl_radius, _curl_taper, _leaf_lift)


func _push_fold_into(leaf: MeshInstance3D, strength: float, origin: Vector2,
		normal: Vector2, radius: float, taper: float, lift: float) -> void:
	if leaf == null:
		return
	var mat := leaf.get_surface_override_material(0) as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("fold_strength", strength)
	mat.set_shader_parameter("fold_origin", origin)
	mat.set_shader_parameter("fold_normal", normal)
	mat.set_shader_parameter("curl_radius", radius)
	mat.set_shader_parameter("curl_taper", taper)
	# The settle lowers the leaf onto the stack it lands on, and the bend is
	# measured from the book's neutral plane, not the leaf's own origin.
	mat.set_shader_parameter("flop_origin_z", leaf.position.z)
	mat.set_shader_parameter("flop_lift", lift)
	if leaf == _active_leaf:
		_push_ride(leaf, _turn_direction)
	else:
		for flight: Dictionary in _flights:
			if flight["leaf"] == leaf:
				_push_ride(leaf, int(flight["dir"]))


## How far the leaf swings up on its hinge at the gutter.
##
## The bend (_fold_shape) curls a sheet that starts out lying on the book: flat
## from the binding to the line it curls from, then the arc. But the paper is
## BOUND, and that line cannot be behind the gutter. A hand pulling a page nearly
## straight up wants a curl so broad it would have to start there — and then the
## sheet is simply an arc that begins AT the gutter, leaving it at a tilt.
##
## That tilt is closed-form. The arc's length is known (the paper from the gutter
## to the grip) and so is where it ends (the hand): chord / length = sin(h) / h
## gives the half-angle h the arc turns through, and the arc leaves the gutter h
## short of the hand's bearing. Zero or less means the curl fits on the page and
## the sheet lies on the book as far as its curl line — every ordinary turn. And
## a hand further from the gutter than there is paper gives h = 0: the leaf taut,
## pointing straight at a hand it cannot reach. One smooth function of where the
## hand is, which matters: this was first a bisection over "does the curl fit at
## this lift?", which is not monotone in the lift, and it found a different
## answer every frame — the page jittered between 90 and 140 degrees and then
## dropped out of it into a roll.
##
## Exact, because the lift is a RIGID hinge on the flat book with the droop
## applied on top (BookFlop.bend_over): nothing here needs refining.
func _solve_leaf_lift(world_pos: Vector3) -> float:
	if _active_leaf == null or _grab_dir == 0:
		return 0.0
	var dir := float(_grab_dir)
	# All the paper there is to reach with, less the stub the binding keeps flat.
	var paper := dir * _grab_anchor.x + _book_width * 0.5 + _spine_width() * 0.5 - FOLD_GUTTER_MARGIN
	# The hand about the gutter, on the FLAT book. The lift is a rigid hinge in that
	# frame and the book's droop goes on top of it, so this is exact — for the
	# page lying on its block and for a hand 25 cm above it alike.
	var plane := _active_leaf.position.z
	var flat := _flop.unbend_over(to_local(world_pos), _turn_direction)
	var across := dir * flat.x
	_hand_across = across
	var up := flat.z - plane
	# Bearings run from -90 (straight below the gutter) round to 270, so that
	# "over the far half" is a number past 90 and not a wrap to a negative one.
	var over := wrapf(atan2(up, across), -PI * 0.5, PI * 1.5)
	if over <= 0.0:
		return 0.0
	# An ideal sheet — inextensible and perfectly limp — turns its first hair of
	# slack into a visible bow: the half-angle goes as the SQUARE ROOT of the
	# slack, so where the hand's distance from the gutter equals the paper's
	# length, 0.9 mm of hand moved the middle of the page 11.6 mm. Paper is
	# stiff: it stays nearly straight and bows gradually. h^2 / (h + h0) is
	# linear in the slack near taut and h - h0 far from it. The grip still lands
	# on the hand exactly — the curl is solved in the leaf's own frame whatever
	# the lift is; this only decides how the turn is shared between the hinge
	# and the bow.
	var bow := _arc_half_angle(Vector2(across, up).length() / maxf(paper, 1e-4))
	bow = bow * bow / (bow + LIFT_BOW_STIFFNESS)
	var lift := clampf(over - bow, 0.0, PI)
	# A leaf up on its hinge must hand over to the rolled-over sheet to LAND: with
	# no hand-over at all, a lifted and bowed page set down on the far half goes
	# 30-34 mm THROUGH the far block at either end of a thick book. So it hands
	# over past the spine, smoothly in the hand's bearing.
	#
	# But landing is about the hand coming DOWN. Faded by bearing alone, a page
	# held up in the air went limp the moment it leaned past upright: the roll
	# laid it flat and the grip trailed the hand by 11-22 cm, well inside the
	# paper's reach (a Quest, 2026-09-20). So the bearing fade only acts as the
	# hand descends onto the far page. Measured, far half, against the old:
	#                            bearing only   this (2-5 cm)
	#     held 5 cm up              109 mm          8 mm
	#     held 10 cm up             219 mm         32 mm  (= the near half: reach)
	#     held 3.5 cm up             70 mm        169 mm
	#     landing, page per hand    1.4 mm/0.5     5.4 mm/0.5
	#     through the far block      never          never
	# Every other band followed a page held at 5 cm WORSE than the old — 5 cm
	# fell inside it. The lift and the roll reach the hand as two very different
	# shapes (standing up and bowed, against flat with a curl), so SOMEWHERE the
	# page has to change between them, and either the change is quick (a settle
	# as it lands) or it is slow and leaves a half-lifted leaf that points at
	# nothing. This puts it where the page is being set down, not carried.
	var lands := 1.0 - smoothstep(LIFT_LANDS_BELOW, LIFT_HELD_ABOVE, up)
	return lift * (1.0 - smoothstep(LIFT_HANDS_OVER_FROM, LIFT_HANDS_OVER_TO, over) * lands)


## h in [0, PI / 2] with sin(h) / h = ratio: half the angle an arc turns through
## when its chord is `ratio` of its length. 1 (or more: out of reach) is a
## straight line. Below 2 / PI the arc would pass a half-circle, which the wrap
## does not draw as an arc; it stops there.
static func _arc_half_angle(ratio: float) -> float:
	if ratio >= 1.0:
		return 0.0
	var lo := 0.0
	var hi := PI * 0.5
	for _n in 24:
		var mid := (lo + hi) * 0.5
		if sin(mid) / mid > ratio:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## The bend that carries the gripped spot `across` the page and `up` off it.
## Returns (radius at the grip, distance from the grip back to the line the sheet
## starts curling from).
##
## This used to be an origami fold: flat sheet, a half-cylinder of radius
## min(up / 2, across / PI), and a flap flipped a full 180 degrees lying flat on
## top. The instant a page was gripped and moved a few millimetres, `across` was
## tiny, the radius hit its 3 mm floor, and a sliver of page SNAPPED over into a
## crease that then slid along. Paper does not do that. Lifted, it takes a broad
## shallow curve and only rolls right over late in the turn.
##
## So the sheet may wrap LESS than half way round, with the grip still on the
## curve. A point the wrap carries through an angle phi round radius r moves
##     across = r (phi - sin phi),   up = r (1 - cos phi)
## — a cycloid, which inverts in closed form up to one scalar solve: up / across
## fixes phi, then r. A small pull is a huge radius and a barely-lifted sheet;
## the curl tightens and rolls over as the hand carries it across. At phi = PI it
## becomes the old rolled-over flap exactly (up = 2r, across = PI r), so a hand
## LOW over the page still gets the flap, and the two meet with no seam.
func _fold_shape(across: float, up: float) -> Vector2:
	var r := up * 0.5
	if up > across * (2.0 / PI):
		r = up / (1.0 - cos(_curl_angle(up / across)))
	# Paper has a stiffness: it will not crease tighter than this by being pulled,
	# and the gripped spot rides a little above a hand skimming the page.
	r = clampf(r, CURL_MIN, CURL_MAX)
	if across >= PI * r:
		return Vector2(r, (across + PI * r) * 0.5)
	return Vector2(r, r * _wrap_angle(across / r))


## phi in (0, PI] with (1 - cos phi) / (phi - sin phi) = ratio, for ratio >= 2 / PI.
## Falls monotonically from infinity to 2 / PI, so it bisects.
static func _curl_angle(ratio: float) -> float:
	var lo := 1e-3
	var hi := PI
	for _n in 24:
		var mid := (lo + hi) * 0.5
		if (1.0 - cos(mid)) / (mid - sin(mid)) > ratio:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## phi in [0, PI] with phi - sin phi = k.
static func _wrap_angle(k: float) -> float:
	var phi := clampf(pow(6.0 * maxf(k, 0.0), 1.0 / 3.0), 1e-4, PI)
	for _n in 6:
		phi = clampf(phi - (phi - sin(phi) - k) / maxf(1.0 - cos(phi), 1e-6), 1e-4, PI)
	return phi


## The bend for a hand at `hand` in the leaf's own (flat, un-lifted) frame:
## [fold normal, radius at the grip, distance grip -> curl line, the furthest that
## distance may be before the curl line crosses the binding]. Empty when the hand
## has not moved off the grip.
func _fold_for(hand: Vector3) -> Array:
	var dir := float(_grab_dir)
	var away := Vector2(hand.x, hand.y) - _grab_anchor
	# The fold's direction comes from which way the hand has gone ACROSS the page,
	# which is only meaningful once it has gone somewhere. A hand that has mostly
	# risen has an in-plane displacement of a few millimetres pointing wherever
	# it drifted — usually along the spine, which the binding rule below rightly
	# refuses, so the page did nothing at all until the hand had travelled. A
	# leaf up on its hinge is being lifted, not corner-folded: its drift along
	# the spine stops steering.
	away.y *= 1.0 - smoothstep(0.0, LIFT_STEERS_STRAIGHT, _leaf_lift)
	var span := away.length()
	if span < 1e-4:
		return []
	# Fold normal points from the curl line back toward where the grip started.
	var normal := -away / span
	var shape := _fold_shape(span, maxf(hand.z, 0.0))

	# The curl line may not cross the BOUND EDGE — the binding holds it, so a
	# bend that would lift any part of the spine edge is impossible. Testing the
	# whole edge, rather than just keeping the fold origin clear of the gutter,
	# is what confines a turn to the spine: a horizontal fold line sails past a
	# point test, and the page hinged over its own top edge.
	#
	# Two things fall out of this instead of needing rules. Dragging parallel to
	# the spine cannot fold the page at all. Neither can dragging outward, away
	# from the binding. Corner drags still work, because their fold line clears
	# the bound edge at both ends.
	var gutter_x := -dir * _book_width * 0.5
	var bound_a := Vector2(gutter_x, -book_height * 0.5)
	var bound_b := Vector2(gutter_x, book_height * 0.5)
	var reach := maxf((bound_a - _grab_anchor).dot(normal), (bound_b - _grab_anchor).dot(normal))
	return [normal, shape.x, shape.y, maxf(-reach - FOLD_GUTTER_MARGIN, 0.0)]


## Solve the bend so the gripped point of the page sits under the hand.
func _update_fold_from_hand(world_pos: Vector3) -> void:
	if _active_leaf == null or _grab_dir == 0:
		return
	if _leaf_rigid:
		_turn_board(world_pos)
		return
	_leaf_lift = _solve_leaf_lift(world_pos)
	var hand: Vector3 = _leaf_local(world_pos, _leaf_lift)
	var dir := float(_grab_dir)
	# How far the grip has been carried toward the far side: half way is over the
	# gutter. NOT how far the curl line has travelled — a page lifted by its edge
	# starts curling from right beside the binding while it has gone nowhere.
	#
	# Measured on the FLAT book (_hand_across, from _solve_leaf_lift), not in the
	# leaf's own frame: over the gutter the leaf is up on its hinge, the hand is
	# foreshortened across it, and the turn read 0.42 and stalled there for the
	# whole width of the gutter instead of passing through a half.
	var paper := dir * _grab_anchor.x + _book_width * 0.5 + _spine_width() * 0.5
	_grip_travel = clampf((paper - _hand_across) / maxf(2.0 * paper, 1e-5), 0.0, 1.0)
	var fold := _fold_for(hand)
	if fold.is_empty():
		# Straight above the grip: nothing to curl, but the lift still has to reach
		# the shader, or a page raised by its edge stays on the book.
		_push_fold(0.0)
		return
	var limit: float = fold[3]
	if limit <= 1e-5:
		# No bend in this direction is possible without tearing the binding.
		_fold_origin = Vector2(dir * (_book_width * 0.5 + 0.01), 0.0)
		_fold_normal = Vector2(dir, 0.0)
		_push_fold(0.0)
		return
	var normal: Vector2 = fold[0]
	# The radius is the one AT THE GRIP. The shader loosens the curl toward the
	# spine by curl_taper, so the uniform it is handed has to be the fore-edge
	# figure that tapers to this one here — solving with one radius and wrapping
	# with another left the gripped spot 11 mm short of the hand.
	var grip_u := clampf(0.5 + dir * _grab_anchor.x / maxf(_book_width, 1e-5), 0.0, 1.0)
	_fold_normal = normal
	_curl_radius = float(fold[1]) / (1.0 + _curl_taper * (1.0 - grip_u))
	_fold_origin = _grab_anchor - normal * minf(float(fold[2]), limit)
	_push_fold(1.0)


## A hardback's cover follows the hand on its hinge alone: the board points at the
## hand about the gutter, on the flat book as _solve_leaf_lift measures it, and
## never curls. A hand, a desktop pointer and a key turn all come through here or
## through _settle_leaf, which carries a board over on its hinge too.
func _turn_board(world_pos: Vector3) -> void:
	var dir := float(_grab_dir)
	var flat := _flop.unbend_over(to_local(world_pos), _turn_direction)
	var across := dir * flat.x
	var up := flat.z - _active_leaf.position.z
	_hand_across = across
	_leaf_lift = clampf(wrapf(atan2(up, across), -PI * 0.5, PI * 1.5), 0.0, PI)
	_grip_travel = _leaf_lift / PI
	_fold_origin = Vector2(dir * (_book_width * 0.5 + 0.01), 0.0)
	_fold_normal = Vector2(dir, 0.0)
	_push_fold(0.0)


## How far through the turn the fold line has travelled, 0 (untouched) to 1
## (laid flat on the far side).
func _turn_progress() -> float:
	if _grab_dir == 0:
		return 0.0
	# A page swung past upright is as turned as one carried past the gutter.
	return maxf(_grip_travel, clampf(_leaf_lift / PI, 0.0, 1.0))


## Spring the page the rest of the way over, or back where it came from.
func _settle_leaf(commit: bool, duration: float = LEAF_SETTLE_TIME,
		from_rest := false) -> void:
	if _active_leaf == null or _grab_dir == 0:
		return
	var dir := float(_grab_dir)
	var to_origin: Vector2
	var to_radius: float
	var to_taper: float
	# The page has to come to rest on the stack it lands on, not float above the
	# one it left. Those two planes are different heights — the receiving stack
	# is usually the thinner one — and the wrap always lifts the flipped half by
	# two crease radii, so the leaf's own plane drops as the fold completes and
	# the crease closes almost flat.
	var to_z := _active_leaf.position.z
	var to_lift := 0.0
	# A hardback's cover is a board: it only ever swings over on its hinge.
	if commit and (_leaf_lift > SETTLE_FALLS_OVER_ABOVE or _leaf_rigid):
		# Held up and let go past halfway: it FALLS OVER. A page carrying the turn
		# on its hinge finishes on its hinge — the lift carries on round to PI and
		# the curl eases out flat — rather than being handed to the roll.
		#
		# Rolling it closed meant winding the lift back down alongside, and the
		# two fought: the hinge swung the page back toward its own side while the
		# roll carried it over, and it slid 24 mm UNDER the page it should land on,
		# only popping on top as the turn ended (a Quest, 2026-09-20). That was
		# harmless only while a page past the spine had no lift left to unwind.
		#
		# At PI the shader gives every point the far half's bend, and a flat leaf
		# lies at its pivot height — flop_origin_z, which is the leaf's own z — so
		# that is brought down onto the far page.
		to_origin = Vector2(dir * (_book_width * 0.5 + 0.01), 0.0)
		to_radius = _curl_radius
		to_taper = _curl_taper
		to_lift = PI
		to_z = _page_plane_z(-_grab_dir) + LEAF_LIFT
	elif commit:
		# Fold line exactly on the book's gutter: the page lands mirrored onto
		# the opposite stack.
		to_origin = Vector2(-dir * (_book_width * 0.5 + _spine_width() * 0.5), 0.0)
		to_radius = CURL_CLOSED
		to_taper = 0.0
		to_z = _page_plane_z(-_grab_dir) - CURL_CLOSED * 2.0 + LEAF_LIFT
	else:
		# Fold line off the fore edge leaves every vertex on the flat side.
		to_origin = Vector2(dir * (_book_width * 0.5 + 0.01), 0.0)
		to_radius = _curl_radius
		to_taper = _curl_taper
	var from_origin := _fold_origin
	var from_normal := _fold_normal
	var to_normal := Vector2(dir, 0.0)
	var from_radius := _curl_radius
	var from_taper := _curl_taper
	var from_z := _active_leaf.position.z
	var from_lift := _leaf_lift
	var leaf := _active_leaf

	if _sfx:
		# How much page is still to travel decides how fast the sweep sounds.
		var remaining := 1.0 - _turn_progress() if commit else _turn_progress()
		_sfx.play_riffle(1.15 - clampf(remaining, 0.0, 1.0) * 0.35)
	_pulse(_grab_ctrl, 0.35, 60)

	if _leaf_tween and _leaf_tween.is_valid():
		_leaf_tween.kill()
	_leaf_tween = create_tween()
	_leaf_tween.set_ease(Tween.EASE_OUT)
	_leaf_tween.set_trans(Tween.TRANS_CUBIC)
	_leaf_tween.tween_method(
		func(t: float) -> void:
			_fold_origin = from_origin.lerp(to_origin, t)
			_fold_normal = from_normal.slerp(to_normal, t)
			_curl_radius = lerpf(from_radius, to_radius, t)
			_curl_taper = lerpf(from_taper, to_taper, t)
			# It ends lying on a block either way: by the roll, the hinge is
			# undone (0); falling over, it is carried the rest of the way (PI).
			_leaf_lift = lerpf(from_lift, to_lift, t)
			if is_instance_valid(leaf):
				leaf.position.z = _descent(from_z, to_z, t) if from_rest else lerpf(from_z, to_z, t)
				if from_rest:
					# The strip still flat on the near block stays on its binding as
					# the leaf comes down (_seat_flights says why).
					(leaf.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter(
						"gutter_dive", maxf(leaf.position.z - LEAF_LIFT - _valley_z(), 0.0))
			_push_fold(1.0),
		0.0, 1.0, duration)
	var settled_dir := _grab_dir
	_leaf_tween.tween_callback(func() -> void: _finish_turn(settled_dir, commit))


func _finish_turn(dir: int, commit: bool) -> void:
	var target := _animate_target
	_animate_target = {}
	# It came down onto the far half's top loose leaf (ride_params) and lies on it.
	var rested := _flop.fan_delta(-dir, 0)
	var own_peel := _leaf_own_peel
	_despawn_active_leaf()
	if _sfx:
		_sfx.play_settle()
	if not commit:
		_set_state(_state)
	elif not target.is_empty():
		# Replaying somebody else's turn: land exactly on the spread they
		# reported, and do not report it back.
		_current_leaf = clampi(int(target["leaf"]), 0, maxi(_leaf_count - 1, 0))
		_set_state(clampi(int(target["state"]), BookState.CLOSED, BookState.LAST_PAGE) as BookState)
	elif dir > 0:
		turn_page_forward()
	else:
		turn_page_backward()
	if commit:
		_rest_on_fan(-dir, rested)
	else:
		# Let go short of the spine: it goes back to where it was taken from.
		_rest_on_fan(dir, own_peel)
	# A page change that arrived mid-drag was held back rather than yanking the
	# page out of the player's hand — apply it now.
	_consume_pending_page()


## Drop a live grab immediately (no spring), e.g. because the book is being
## resized or reloaded underneath it.
func _abort_grab() -> void:
	if _grab_dir == 0:
		return
	var was_state := _state
	var dir := _turn_direction
	var own_peel := _leaf_own_peel
	_despawn_active_leaf()
	_set_state(was_state)
	if dir != 0:
		_rest_on_fan(dir, own_peel)


func _on_page_grab_begin(dir: int, world_pos: Vector3) -> void:
	if _pages_locked or _grab_dir != 0 or _page_count == 0 or not _flights.is_empty():
		return
	if not _spawn_leaf(dir):
		return
	_grab_dir = dir
	# The spot you gripped is the spot that follows your hand.
	var local: Vector3 = _leaf_local(world_pos)
	_grab_anchor = Vector2(
		clampf(local.x, -_book_width * 0.5, _book_width * 0.5),
		clampf(local.y, -book_height * 0.5, book_height * 0.5))
	_fold_origin = Vector2(float(dir) * (_book_width * 0.5 + 0.01), 0.0)
	_fold_normal = Vector2(float(dir), 0.0)
	_curl_radius = CURL_MIN
	_curl_taper = CURL_TAPER
	_push_fold(0.0)
	# The sheet lifting off the stack: brief and high, not the full sweep.
	if _sfx:
		_sfx.play_riffle(1.35)
	# Cached now: PageGrab has already let go of the controller by the time it
	# reports the release, so the settle pulse could not look it up again.
	var zone := _grab_right if dir > 0 else _grab_left
	_grab_ctrl = zone.held_by() if zone else null
	_pulse(_grab_ctrl, 0.25, 40)


## Short rumble on the hand holding the page. Uses the project's XRTools rumble
## manager rather than raw haptic pulses, matching retro_controller.gd.
func _pulse(ctrl: XRController3D, magnitude: float, ms: int) -> void:
	if not is_instance_valid(ctrl):
		return
	var event := XRToolsRumbleEvent.new()
	event.magnitude = magnitude
	event.duration_ms = ms
	XRToolsRumbleManager.add(&"page_turn", event, [ctrl.tracker])


func _on_page_grab_move(world_pos: Vector3) -> void:
	_update_fold_from_hand(world_pos)


func _on_page_grab_end(_dir: int) -> void:
	if _grab_dir == 0 or _active_leaf == null:
		return
	_settle_leaf(_turn_progress() >= TURN_COMMIT)


func _process(delta: float) -> void:
	if _turn_cooldown > 0.0:
		_turn_cooldown -= delta
	_drain_uploads()
	_update_hints_and_detect_grip()


# ── Flop ──────────────────────────────────────────────────────────────────────

func _on_flop_picked_up(_pickable: Variant) -> void:
	if is_physics_processing():
		return
	# Waking from rest: whatever pose history the sim has is from the last time
	# it was held, and differencing across that gap would read as a violent jerk.
	_flop.reset()
	set_physics_process(true)


## How far in from the book's edge a hand reaching from outside takes hold.
const GRIP_INSET := 0.015


## Where on the book a hand at `local` takes hold: the nearest point of the book
## as it currently lies (a shut book only exists on one side of the gutter), a
## little in from the edge. A hand already on the book holds it right there.
func _grip_point(local: Vector3) -> Vector3:
	var col := $CollisionShape3D as CollisionShape3D
	var half := (col.shape as BoxShape3D).size * 0.5
	var inset := minf(GRIP_INSET, half.x * 0.5)
	return Vector3(
		clampf(local.x, col.position.x - half.x + inset, col.position.x + half.x - inset),
		clampf(local.y, -half.y + inset, half.y - inset),
		0.0)


## Hold the book WHERE it was taken, with either hand.
##
## An object with no authored grab point has its ORIGIN pulled into the hand
## (pickable.gd's local patch), which is right for a cartridge and wrong for a
## book: its origin is the spine, so every hold was a hold by the spine, a hand
## could never be on an end, and a second hand had nowhere distinct to go. The
## patch's actual purpose — nothing left dangling at arm's length — is kept: the
## book still flies in, but only until the nearest point of it is in the hand.
##
## The second hand also AIMS. Two hands that each merely vote on the pose average
## a raised hand into a half-height lift; aiming tilts the book toward it, which
## is what a hand on each end is for.
func pick_up(by: Node3D) -> void:
	var second := is_picked_up()
	super.pick_up(by)
	# A laser pickup flies the book to the hand by its own rule, and a snap zone
	# is not a hand at all.
	if not is_picked_up() or not (by is XRToolsFunctionPickup) or by.get("picked_up_ranged"):
		return
	var grab: Grab = _grab_driver.get_grab(by)
	if grab == null or grab.point != null:
		return
	grab.transform = Transform3D(global_basis.inverse() * grab.by.global_basis,
		_grip_point(to_local(grab.by.global_position)))
	if second:
		grab.drive_aim = 1.0


## Where the hands have hold of the book, in its own space: the grip points, not
## the hands themselves, which two-handed can drift a little off them. INF = no
## such hand.
func _flop_grips() -> Array[Vector3]:
	var grips: Array[Vector3] = [Vector3.ZERO, Vector3.INF]
	var desktop := desktop_reading_grips()
	if not desktop.is_empty():
		return desktop
	if _grab_driver == null:
		return grips
	if is_instance_valid(_grab_driver.primary):
		grips[0] = _grab_driver.primary.transform.origin
	if is_instance_valid(_grab_driver.secondary):
		grips[1] = _grab_driver.secondary.transform.origin
	return grips


## A book caught into the desktop hand is read the way a person reads one: held by its OUTER edges, one on each
## side of an open spread (the cover's free edge when it is shut), so the pages are held out flat instead of
## hanging from the middle. {} for any other hold, which keeps the grab point's own grips.
func desktop_reading_grips() -> Array[Vector3]:
	var none: Array[Vector3] = []
	var by := get_picked_up_by() if is_picked_up() else null
	if by == null or not by.is_in_group("desktop_hand") or _page_count == 0 or _book_width <= 0.0:
		return none
	var reach := _book_width * 0.8
	var out: Array[Vector3] = []
	match _state:
		BookState.CLOSED:
			out = [Vector3(reach, 0.0, 0.0), Vector3.INF]
		BookState.LAST_PAGE:
			out = [Vector3(-reach, 0.0, 0.0), Vector3.INF]
		_:
			var x := _spine_width() * 0.5 + reach
			out = [Vector3(-x, 0.0, 0.0), Vector3(x, 0.0, 0.0)]
	return out


## A hand is what makes a book hang. A snap zone holds it too, but a book filed
## on a shelf is supported along its whole length and should stay flat.
func _flop_holder() -> Node3D:
	if not is_picked_up():
		return null
	var by := get_picked_up_by()
	if by == null or by is XRToolsSnapZone:
		return null
	return by


## The body is FROZEN while held and driven by the grab driver (physics priority
## -80), so its own velocities read zero. Everything here comes from the pose,
## sampled after the driver has written this tick's.
func _physics_process(delta: float) -> void:
	if _page_count == 0:
		set_physics_process(false)
		return
	var held := _flop_holder() != null
	var grips := _flop_grips()
	_flop.set_support(held, grips[0], grips[1])
	_update_fan_lids()
	_meet_room(held)
	_flop.drive_from_pose(delta, global_transform, held)
	_log_contact()
	_push_flop(false)
	if not held and _flop.is_settled():
		# Snap the last fraction of a degree out, so a book at rest is exactly
		# the flat book and takes the shaders' no-bend path.
		_flop.reset()
		_push_flop(true)
		set_physics_process(false)


## What the pages meet this tick: look at one row of the room, then place every
## surface found and every free fingertip against the book as it is now. Not
## held, nothing: the patches and fingers are dropped and the book relaxes flat.
func _meet_room(held: bool) -> void:
	if not held or floppiness <= 0.0 or not is_inside_tree():
		if not _room_rows.is_empty() or not _flop.patches.is_empty() or not _flop.fingers.is_empty():
			_room_rows.clear()
			_flop.patches.clear()
			_flop.fingers.clear()
			# Said now: the tick may switch off before the quiet count runs out,
			# and the next hold would never say it met anything.
			if _contact_said:
				_contact_said = false
				print("[PDFBook] pages clear of everything again (put down)")
		return
	_look_at_room()
	_place_room()
	_place_fingers()


## Cast the next row round (each side's top and bottom edge in turn): eight short
## rays, so the four rows are fresh every four ticks and no tick casts thirty.
## At the start of each round, first ask whether anything is within reach of the
## pages at all (_room_near): a book held up in the air casts no rays, and its
## rows are dropped.
func _look_at_room() -> void:
	var rows := BookFlop.CONTACT_ROWS.size()
	if _room_next == 0:
		_room_empty = not _room_near()
		if _room_empty:
			_room_rows.clear()
	if _room_empty:
		_room_next = (_room_next + 1) % (2 * rows)
		return
	for _n in 2 * rows:
		var index := _room_next
		_room_next = (_room_next + 1) % (2 * rows)
		@warning_ignore("integer_division")
		var dir := -1 if index / rows == 0 else 1
		if not _flop.is_active(dir):
			_room_rows.erase(index)
			continue
		_room_rows[index] = _cast_row(dir, index % rows)
		return


## Anything of the room's within the pages' reach: as far out as a page goes from
## the binding, and as far again as a ray looks down from it.
func _room_near() -> bool:
	if _near_query == null:
		_near_query = PhysicsShapeQueryParameters3D.new()
		_near_query.shape = SphereShape3D.new()
		_near_query.collision_mask = ROOM_MASK
		_near_query.exclude = _own_rids()
	(_near_query.shape as SphereShape3D).radius = _book_width + _spine_width() + ROOM_DROP
	_near_query.transform = Transform3D(Basis.IDENTITY, global_position)
	return not get_world_3d().direct_space_state.intersect_shape(_near_query, 1).is_empty()


## The book's own bodies. The pointer box is on the pointer layer, out of the mask
## anyway, and the page zones are areas, which a ray does not meet.
func _own_rids() -> Array[RID]:
	var own: Array[RID] = [get_rid()]
	var pointer := get_node_or_null("PointerArea") as CollisionObject3D
	if pointer:
		own.append(pointer.get_rid())
	return own


## One row of a half, from the binding out to the fore edge, as the printer looks
## round its paper:
##   from each point to the next along the block, for what the half runs into
##   (a wall, a console, the table it is swung down onto);
##   down from each point, from the LOWEST sheet there (the cover, the page, or a
##   loose leaf hanging below a book turned over), for what it hangs over.
## Found under points side by side, one flat surface is one patch: a table is
## four of them, not sixteen, and the sim looks at each once.
## A hit: [centres (world, one per column), normal, depth, row, first column, last
## column, reach, dir, collider name].
func _cast_row(dir: int, row: int) -> Array:
	var hits: Array = []
	var space := get_world_3d().direct_space_state
	var own := _own_rids()
	var down := (ProjectSettings.get_setting("physics/3d/default_gravity_vector", Vector3.DOWN) as Vector3).normalized()
	var xf := global_transform
	var y: float = BookFlop.CONTACT_ROWS[row] * book_height * 0.5
	var root := _flop.column_points(dir, _flop.gutter_gap, y)
	var last := xf * ((root[0] + root[1]) * 0.5)
	var columns := BookFlop.CONTACT_S.size()
	var run: Array = []
	for col in columns:
		var pts := _flop.column_points(dir, BookFlop.CONTACT_S[col] * _flop.page_width(), y)
		var mid := xf * ((pts[0] + pts[1]) * 0.5)
		var low := xf * pts[0]
		for p in pts:
			if (xf * p).dot(down) > low.dot(down):
				low = xf * p
		var crossed := _room_ray(space, last, mid, own)
		if not crossed.is_empty():
			var normal: Vector3 = crossed["normal"]
			var behind := normal.dot((crossed["position"] as Vector3) - mid)
			# It reaches every point beyond it: they are all on the far side.
			hits.append([PackedVector3Array([crossed["position"]]), normal,
				maxf(ROOM_DEPTH, behind + BookFlop.CONTACT_SKIN * 2.0), row, col, columns - 1, ROOM_REACH, dir,
				_collider_name(crossed)])
		var under := _room_ray(space, low - down * ROOM_LIFT, low + down * ROOM_DROP, own)
		if not run.is_empty() and (under.is_empty() or not _same_surface(run, under)):
			hits.append(_surface_run(run, row, dir))
			run = []
		if not under.is_empty():
			if run.is_empty():
				run = [PackedVector3Array(), under["normal"], col, _collider_name(under), under["rid"]]
			var centres: PackedVector3Array = run[0]
			centres.append(under["position"])
			run[0] = centres
		last = mid
	if not run.is_empty():
		hits.append(_surface_run(run, row, dir))
	return hits


## Whether a hit is on the flat surface a run of them is on: the same body, the
## same way up, and in its plane to a millimetre.
static func _same_surface(run: Array, hit: Dictionary) -> bool:
	var normal: Vector3 = run[1]
	var at: Vector3 = (run[0] as PackedVector3Array)[0]
	return hit["rid"] == run[4] and normal.dot(hit["normal"]) > 0.999 \
		and absf(normal.dot((hit["position"] as Vector3) - at)) < 0.001


static func _surface_run(run: Array, row: int, dir: int) -> Array:
	var centres: PackedVector3Array = run[0]
	return [centres, run[1], ROOM_DEPTH, row, int(run[2]), int(run[2]) + centres.size() - 1, ROOM_REACH, dir, run[3]]


func _room_ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, own: Array[RID]) -> Dictionary:
	if from.distance_squared_to(to) < 1e-10:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, ROOM_MASK, own)
	return space.intersect_ray(query)


static func _collider_name(hit: Dictionary) -> String:
	var collider := hit.get("collider") as Node
	return String(collider.name) if collider != null else "?"


## Every surface the rows have found, into the book's frame as it is now.
func _place_room() -> void:
	_flop.patches.clear()
	var inv := global_transform.affine_inverse()
	var covector := global_basis.transposed()
	for hits: Array in _room_rows.values():
		for hit: Array in hits:
			var cov := covector * (hit[1] as Vector3)
			var n := cov.normalized()
			var unit := cov.length()
			var centres := PackedVector3Array()
			for at: Vector3 in (hit[0] as PackedVector3Array):
				centres.append(inv * at)
			_flop.patches.append([n, n.dot(centres[0]), centres, float(hit[6]) / unit, float(hit[2]) / unit,
				int(hit[7]), int(hit[3]), int(hit[4]), int(hit[5])])


## Every fingertip that is free to push: not the hand holding the book (it is not
## poking while it holds anything) and not the one turning a page of it.
func _place_fingers() -> void:
	_flop.fingers.clear()
	var inv := global_transform.affine_inverse()
	var near := _book_width * 1.5 + 0.05
	for index in _controllers.size():
		# Checked before the cast: casting an instance that has been freed is an error.
		var node: Variant = _controllers[index]
		if not is_instance_valid(node):
			continue
		var ctrl := node as XRController3D
		if ctrl == null or not ctrl.get_is_active() or ctrl == _grab_ctrl or not PokeTip.is_poking(ctrl):
			continue
		var tip := inv * PokeTip.tip_of(ctrl)
		if tip.length() <= near:
			_flop.fingers.append([tip, BookFlop.FINGER_RADIUS, index])


## Said when the pages start meeting something and when they have been clear of
## everything for a while — never per tick.
func _log_contact() -> void:
	var points: int = _flop.contacts[0] + _flop.contacts[1]
	if points > 0:
		_contact_quiet = 0
		if not _contact_said:
			_contact_said = true
			var names := PackedStringArray()
			for hits: Array in _room_rows.values():
				for hit: Array in hits:
					if not names.has(hit[8]) and names.size() < 4:
						names.append(hit[8])
			print("[PDFBook] pages meet something: %d point(s) left, %d right, %d of them a fingertip; surfaces near: %s" % [
				_flop.contacts[0], _flop.contacts[1], _flop.finger_contacts,
				", ".join(names) if not names.is_empty() else "none"])
	elif _contact_said:
		_contact_quiet += 1
		if _contact_quiet >= CONTACT_LOG_QUIET:
			_contact_said = false
			print("[PDFBook] pages clear of everything again")


## Where each half's cover and page lie, and its loose leaves, for contact.
func _set_contact_frame() -> void:
	var faces: Array[Vector2] = [Vector2(INF, -INF), Vector2(INF, -INF)]
	for entry: Array in _flop_sheets:
		var i := 1 if int(entry[1]) > 0 else 0
		var z := _book_xform(entry[2]).origin.z
		faces[i] = Vector2(minf(faces[i].x, z), maxf(faces[i].y, z))
	var tops: Array[float] = [0.0, 0.0]
	for i in 2:
		if not faces[i].is_finite():
			faces[i] = Vector2.ZERO
		tops[i] = _page_plane_z(1 if i == 1 else -1) + FAN_LIFT * float((_fan_leaves[i] as Array).size())
	_flop.set_contact_frame(book_height, faces[0], faces[1], tops[0], tops[1], FAN_LIFT)


## Tell the sim what the book is now, and find every surface that hangs from
## the binding. Called whenever the layout changes: a state change, a page
## crossing the gutter, a resize.
func _refresh_flop() -> void:
	if _page_count == 0 or _left_stack == null:
		return
	var left := 0
	var right := 0
	var covers_left := 0
	var covers_right := 0
	match _state:
		BookState.CLOSED:
			right = _leaf_count
			covers_right = 2
		BookState.LAST_PAGE:
			left = _leaf_count
			covers_left = 2
		BookState.OPEN:
			left = _current_leaf + 1
			right = _leaf_count - _current_leaf - 1
			covers_left = 1
			covers_right = 1
	# A shut book is one bound block: it can bend, but it has no free hinge —
	# hinging is opening, and opening is a page turn, which is synced state.
	# Only an open spread fans, and the last leaf on a side stays put: it is the
	# page the block is showing.
	var open := _state == BookState.OPEN
	var fan_max := FAN_LEAVES_DESKTOP if QualityManager.is_desktop() else FAN_LEAVES_QUEST
	_flop.floppiness = floppiness
	_flop.hardback = hardback
	_flop.gutter_gap = _spine_width() * 0.5
	_flop.configure(_book_width + _spine_width() * 0.5, left, right, covers_left, covers_right, open,
		mini(left - 1, fan_max) if open else 0, mini(right - 1, fan_max) if open else 0)

	_flop_sheets.clear()
	_flop_blocks.clear()
	for sheet: MeshInstance3D in [_cover_mesh, _back_cover_mesh, _left_stack_top, _right_stack_top]:
		_register_flop_sheet(sheet)
	for stack: MeshInstance3D in [_left_stack, _right_stack]:
		var edge := stack.get_surface_override_material(0) as ShaderMaterial
		if edge == null:
			continue
		var dir := 1 if stack == _right_stack else -1
		# The block shader only learns these on an open spread today, where the
		# gutter dive needs them. The bend needs them in every state.
		edge.set_shader_parameter("page_size", Vector2(_book_width, book_height))
		edge.set_shader_parameter("spine_sign", float(dir))
		edge.set_shader_parameter("z_scale", stack.scale.z)
		edge.set_shader_parameter("flop_gutter_gap", _spine_width() * 0.5)
		edge.set_shader_parameter("flop_origin_z", stack.position.z)
		# Local space, so the box's own Z scale has to be divided back out.
		var reach := (_book_width + PAPER_AABB_MARGIN) / maxf(stack.scale.z, 1e-4)
		stack.custom_aabb = AABB(
			Vector3(-_book_width - PAPER_AABB_MARGIN, -book_height * 0.5 - PAPER_AABB_MARGIN, -reach),
			Vector3((_book_width + PAPER_AABB_MARGIN) * 2.0, book_height + PAPER_AABB_MARGIN * 2.0, reach * 2.0))
		_flop_blocks.append([edge, dir, stack])
		_outline_frame(stack, Vector4(stack.position.z, 1.0, float(dir), stack.scale.z))
	_seat_fan()
	_set_contact_frame()
	_push_flop(true)
	_snap_layout()
	# A book reloaded or resized while it is in somebody's hand was disarmed by
	# _cleanup() and will not be picked up again to re-arm it.
	if _flop_holder() != null:
		set_physics_process(true)


## A layout change takes effect NOW, not over the next physics tick.
##
## The project runs with physics interpolation on, so a child's transform set from
## _process is eased in over a tick — while a shader uniform lands at once. When a
## page turn finishes the blocks change their Z scale, and the block shader is told
## that scale (z_scale) to take the bend out through it and back. For one frame the
## shader divided by the new scale and the node still applied the old one: the
## error grows with the distance from the gutter, so on a drooping book the whole
## block splayed out from the binding, through its cover underneath (a white flash
## across one side of the back of the book) or through the page on top of it. Only
## the children: resetting the book itself would snap a held book to its hand.
func _snap_layout() -> void:
	if not is_inside_tree():
		return
	for node: Node3D in [_left_stack, _right_stack, _cover_mesh, _back_cover_mesh, _spine_node, _fan_root]:
		if node:
			node.reset_physics_interpolation()


## The pick-up outline (PickableHighlight) is drawn from a flat COPY of each cover
## and block, so it has to be told the bend the real ones hang by, or it floats in
## the air where the flat book would be while the book droops away under it.
func _outline_param(src: MeshInstance3D, param: StringName, value: Variant) -> void:
	var highlight := get_node_or_null("PickableHighlight") as PickableHighlight
	if highlight:
		highlight.set_source_param(src, param, value)


## ...and where that mesh sits in the book: (origin Z, which way its +Z points,
## which way its +X points away from the gutter, its Z scale).
func _outline_frame(src: MeshInstance3D, frame: Vector4) -> void:
	_outline_param(src, &"flop_frame", frame)
	_outline_param(src, &"flop_page", Vector2(_book_width, _spine_width() * 0.5))


## Where a node sits relative to the book, without going through global space
## (this runs before the book is necessarily in the tree).
func _book_xform(node: Node3D) -> Transform3D:
	var xf := node.transform
	var up := node.get_parent() as Node3D
	while up != null and up != self:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	return xf


func _register_flop_sheet(sheet: MeshInstance3D) -> void:
	var mat := sheet.get_surface_override_material(0) as ShaderMaterial
	if mat == null:
		return
	var xf := _book_xform(sheet)
	mat.set_shader_parameter("flop_gutter_gap", _spine_width() * 0.5)
	mat.set_shader_parameter("flop_origin_z", xf.origin.z)
	# The covers are turned 180 degrees about Y in most states, which points
	# their own +Z at the book's -Z.
	mat.set_shader_parameter("flop_z_sign", -1.0 if xf.basis.z.z < 0.0 else 1.0)
	_flop_sheets.append([mat, 1 if xf.origin.x >= 0.0 else -1, sheet])
	_outline_frame(sheet, Vector4(xf.origin.z, -1.0 if xf.basis.z.z < 0.0 else 1.0,
		float(mat.get_shader_parameter("spine_sign")) if mat.get_shader_parameter("spine_sign") != null else 1.0, 1.0))


## Hand the solved bend to every surface. One set of numbers per side, written
## to all of that side's materials together — a block given a different bend
## from the sheet on top of it comes straight through the page.
func _push_flop(force: bool) -> void:
	var left := _flop.params(-1)
	var right := _flop.params(1)
	var moved := force \
		or left.distance_squared_to(_flop_pushed[0]) > 1e-10 \
		or right.distance_squared_to(_flop_pushed[1]) > 1e-10
	if moved:
		_flop_pushed[0] = left
		_flop_pushed[1] = right
		for entry: Array in _flop_sheets:
			var mat: ShaderMaterial = entry[0]
			var own := right if int(entry[1]) > 0 else left
			mat.set_shader_parameter("flop_own", own)
			mat.set_shader_parameter("flop_far", left if int(entry[1]) > 0 else right)
			mat.set_shader_parameter("stack_own", own)
			mat.set_shader_parameter("stack_far", left if int(entry[1]) > 0 else right)
		for entry: Array in _flop_blocks:
			var mat: ShaderMaterial = entry[0]
			mat.set_shader_parameter("flop_own", right if int(entry[1]) > 0 else left)
		if _grab_right:
			_seat_page_grab(_grab_right, 1)
			_seat_page_grab(_grab_left, -1)
		# The pick-up outline is drawn from flat copies of these same meshes.
		for entry: Array in _flop_sheets + _flop_blocks:
			_outline_param(entry[2], &"flop_own", right if int(entry[1]) > 0 else left)
		# The binding is the one rigid piece, so no shader moves it: when a
		# spread sags between two hands the gutter drops, and the spine with it.
		_spine_node.position.z = _spine_rest_z + _flop.sag()
	# The fan moves on its own springs, so it is not covered by the test above —
	# and a sheet coming down rests on its top leaf, so follows it every tick.
	_sync_fan(-1)
	_sync_fan(1)
	if _active_leaf:
		_push_leaf_flop(_active_leaf, _turn_direction, left, right)
	for flight: Dictionary in _flights:
		_push_leaf_flop(flight["leaf"], int(flight["dir"]), left, right)


## A sheet crossing the gutter in mid-air hangs off both halves of the book.
func _push_leaf_flop(leaf: MeshInstance3D, dir: int, _left: Vector4, _right: Vector4) -> void:
	var leaf_mat := leaf.get_surface_override_material(0) as ShaderMaterial
	if leaf_mat == null:
		return
	leaf_mat.set_shader_parameter("flop_gutter_gap", _spine_width() * 0.5)
	# The one sheet that crosses the gutter in mid-air.
	leaf_mat.set_shader_parameter("flop_cross", 1.0)
	leaf_mat.set_shader_parameter("flop_origin_z", leaf.position.z)
	_push_ride(leaf, dir)


## Past the gutter a turning sheet comes down onto the far half's top loose leaf
## and rests on it (BookFlop.ride_params), rather than onto the block through
## them. From the sheet as it is NOW: the turn's tweens move it between physics
## ticks, and a ride worked out for where it was a frame earlier left the last
## frames of a landing drawn under the leaf it was coming down on.
func _push_ride(leaf: MeshInstance3D, dir: int) -> void:
	var leaf_mat := leaf.get_surface_override_material(0) as ShaderMaterial
	if leaf_mat == null:
		return
	leaf_mat.set_shader_parameter("stack_own", _flop.params(dir))
	leaf_mat.set_shader_parameter("stack_far", _flop.params(-dir))
	if not _flop.rest_on_fan:
		leaf_mat.set_shader_parameter("flop_own", _flop.params(dir))
		leaf_mat.set_shader_parameter("flop_far", _flop.params(-dir))
		return
	# Its own half: from where it floated when it was taken off the fan, over the
	# leaves left under it. The far half: on that half's top loose leaf.
	var own_peel := _leaf_own_peel
	for flight: Dictionary in _flights:
		if flight["leaf"] == leaf:
			own_peel = float(flight.get("own_peel", 0.0))
	var own_base := _flop.fan_params_at(dir, own_peel)
	var far_base := _flop.fan_params(-dir, 0)
	if leaf == _active_leaf:
		# Its spine strip dives into the gutter by as much as the block it lies on
		# does. Kept from the half it left, a page that FELL over from a thick half
		# plunged its strip 9.6 mm into a far valley 0.2 mm deep, 15 mm through the
		# leaves there (a hand let go held up; a sprung page already took the dive
		# down with it). Its own block's while on its own half, following its height
		# as it comes down, and the far block's once it lies over there.
		var own_dive := maxf(leaf.position.z - LEAF_LIFT - _valley_z(), 0.0)
		var far_dive := _gutter_dive_for(_page_plane_z(-dir))
		var over := smoothstep(PI * 0.5, PI, _leaf_lift)
		leaf_mat.set_shader_parameter("gutter_dive", lerpf(own_dive, far_dive, over))
	var own_extra := _ride_clearance(leaf, dir, dir, own_base)
	var far_extra := _ride_clearance(leaf, dir, -dir, far_base)
	_seat_fan_under(dir, leaf.position.z)
	if leaf == _active_leaf:
		_flop.set_turn_extra(dir, own_extra)
		_flop.set_ride_extra(-dir, far_extra)
		leaf_mat.set_shader_parameter("flop_own", _flop.turn_params(dir))
		leaf_mat.set_shader_parameter("flop_far", _flop.ride_params(-dir))
	else:
		leaf_mat.set_shader_parameter("flop_own", own_base + Vector4(own_extra, 0.0, 0.0, 0.0))
		leaf_mat.set_shader_parameter("flop_far", far_base + Vector4(far_extra, 0.0, 0.0, 0.0))


## How much higher at the binding a sheet turned off `dir`'s half has to ride on
## `half` (the far one, -dir, or its own, dir) than `base` puts it, so that no part
## of it over that half is under the top loose leaf there.
##
## Riding the leaf's own bend is not enough: a sheet crossing the gutter takes the
## binding's turn over an arc that widens with its height (BookFlop.hinge_len_at),
## and the leaf under it does not, so the high loop of a sheet in mid-roll came
## out 4-10 mm UNDER the leaf it was meant to be on. Measured from the leaf and
## the sheet as they are, never from the extra already applied — the leaf follows
## the sheet down no more than the sheet follows the leaf up, so nothing ratchets.
## The same holds on the sheet's own half, over the leaves left under it when it
## was taken off the fan: a loose curl up there came out 19 mm under the leaf
## below it, which is capped at the sheet's own peel and does not follow it.
## It is 0 once the sheet lies flat, which is where it lands: on the leaf. Faded in
## over the first FAN_SHOW of peel, so a fan lying shut changes nothing.
func _ride_clearance(leaf: MeshInstance3D, dir: int, half: int, base: Vector4) -> float:
	var peel := _flop.fan_delta(half, 0)
	if not _flop.rest_on_fan or _flop.fan_count(half) == 0 or peel <= 0.0:
		return 0.0
	var mat := leaf.get_surface_override_material(0) as ShaderMaterial
	if mat == null:
		return 0.0
	var top_leaf := (_fan_leaves[1 if half > 0 else 0] as Array)[0] as MeshInstance3D
	var ride := _flop.fan_params(half, 0)
	var own := half == dir
	var strength: float = _param_or(mat, "fold_strength", 0.0)
	var origin: Vector2 = _param_or(mat, "fold_origin", Vector2.ZERO)
	var normal: Vector2 = _param_or(mat, "fold_normal", Vector2(1.0, 0.0))
	var radius: float = _param_or(mat, "curl_radius", 0.01)
	var taper: float = _param_or(mat, "curl_taper", 0.0)
	var lift: float = _param_or(mat, "flop_lift", 0.0)
	var pivot_z: float = _param_or(mat, "flop_origin_z", leaf.position.z)
	normal = normal.normalized() if normal.length() > 1e-6 else Vector2(1.0, 0.0)
	var dive: float = _param_or(mat, "gutter_dive", 0.0)
	var top_mat := top_leaf.get_surface_override_material(0) as ShaderMaterial
	var top_dive: float = _param_or(top_mat, "gutter_dive", 0.0)
	var gap := _spine_width() * 0.5
	# Where the sheet is, on the flat book: its rest shape, the fold, then its own
	# hinge — which turns the rest shape over with it. A page let go with its lift
	# up FALLS over (lift -> PI), so its bow faces down into the leaf it lands on
	# while the leaf bows up to meet it: left out, that put the whole landing page
	# under the top leaf until it popped out on top as the turn finished.
	var points: Array[Vector3] = []
	for u: float in FAN_LID_U:
		for v: float in FAN_LID_V:
			var p := Vector2(float(dir) * (u - 0.5) * _book_width, (v - 0.5) * book_height)
			# The dive is paper going down into the gutter, so the sheet reaches less
			# far across it (paper.gdshader's arc-length shift): up to half the dive,
			# 5 mm on a thick book, into the binding's tight bend.
			p.x -= float(dir) * dive * exp(-u * REST_GUTTER_FALLOFF) * 0.5
			# Its shape turned with the hinge (rest_turn), its dive into the gutter
			# added after it, as paper.gdshader does.
			var dive_z := -dive * exp(-u * REST_GUTTER_FALLOFF)
			var shape_z := _paper_rest_z(u, v, dive) - dive_z
			var z := shape_z * cos(lift) + (0.0 if lift != 0.0 else dive_z)
			var d := (p - origin).dot(normal)
			if strength > 0.0 and d > 0.0:
				var r := maxf(radius * (1.0 + taper * (1.0 - u)), 1e-4)
				var fold_pt := p - normal * d
				if d / r < PI:
					p = fold_pt + normal * (r * sin(d / r))
					z += r * (1.0 - cos(d / r))
				else:
					p = fold_pt - normal * (d - PI * r)
					z += 2.0 * r
			var lifted := Vector2(float(dir) * (leaf.position.x + p.x),
				leaf.position.z + z - pivot_z).rotated(lift)
			if (lifted.x >= 0.0) == own:
				points.append(Vector3(absf(lifted.x), lifted.y + pivot_z + (dive_z if lift != 0.0 else 0.0), v))
	# An extra angle at the binding only reaches a point fully once it is past
	# the sheet's (widened) hinge arc — a point inside it gets the share of the arc
	# it is out along, and a curl high over the page widens that arc past the
	# page's own width — so each point's shortfall is scaled by that share, then
	# measured again with it applied.
	var extra := 0.0
	for pass_i in 6:
		var missing := 0.0
		var rides := base + Vector4(extra, 0.0, 0.0, 0.0)
		for pt: Vector3 in points:
			var b := BookFlop.bend_sz(pt.x, pt.y, rides, BookFlop.hinge_len_at(pt.y))
			var at := Vector2(b.x, b.y - ride.w)
			var reach := at.length()
			if reach < _book_width * FAN_LID_U[0]:
				continue
			# The leaf at the same distance from the gutter (its arc is a little
			# longer than its chord).
			var arc_s := reach
			var on := Vector2.ZERO
			for step in 3:
				var u_on := clampf((arc_s - gap) / _book_width, 0.0, 1.0)
				var lb := BookFlop.bend_sz(arc_s, top_leaf.position.z + _paper_rest_z(u_on, pt.z, top_dive), ride)
				on = Vector2(lb.x, lb.y - ride.w)
				arc_s *= reach / maxf(on.length(), 1e-5)
			var share := clampf(pt.x / BookFlop.hinge_len_at(pt.y), 0.2, 1.0)
			missing = maxf(missing, (on.angle() - at.angle() + RIDE_CLEARANCE / reach) / share)
		if missing <= 1e-4:
			break
		extra += missing
	return extra * smoothstep(0.0, FAN_SHOW, peel)


# ── Fan: loose leaves that peel off when the book is tipped over ──────────────

## Build the loose leaves. They are ordinary page sheets that spend almost all
## of their life hidden: face-up, gravity pins the fan shut at exactly zero and
## none of them is drawn.
func _build_fan() -> void:
	if _fan_root:
		_fan_root.queue_free()
	_fan_root = Node3D.new()
	_fan_root.name = "Fan"
	add_child(_fan_root)
	_fan_leaves = [[], []]
	_fan_shown = [0, 0]
	for i in 2:
		var tween := _fan_settle_tween[i] as Tween
		if tween and tween.is_valid():
			tween.kill()
	_fan_settle = [null, null]
	_fan_settle_tween = [null, null]
	_fan_settle_peel = [0.0, 0.0]
	var count := FAN_LEAVES_DESKTOP if QualityManager.is_desktop() else FAN_LEAVES_QUEST
	var subdiv := SPREAD_SUBDIV_DESKTOP if QualityManager.is_desktop() else SPREAD_SUBDIV_QUEST
	for i in 2:
		for k in count:
			var leaf := MeshInstance3D.new()
			leaf.name = "Fan%s%d" % ["R" if i == 1 else "L", k]
			var quad := QuadMesh.new()
			quad.size = Vector2(_book_width, book_height)
			quad.subdivide_width = subdiv.x
			quad.subdivide_depth = subdiv.y
			leaf.mesh = quad
			_set_paper_aabb(leaf, _book_width, book_height)
			# It bends; an inverted-hull outline copy would not.
			leaf.add_to_group("outline_exclude")
			leaf.visible = false
			_fan_root.add_child(leaf)
			var mat := _ensure_paper_material(leaf, false)
			# The top loose leaf highest, the deepest just above the block's page.
			mat.set_shader_parameter("stack_layer", STACK_FAN_DEEPEST + float(count - 1 - k))
			mat.set_shader_parameter("spine_density", SPINE_DENSITY_REST)
			mat.set_shader_parameter("spine_sign", 1.0 if i == 1 else -1.0)
			mat.set_shader_parameter("flop_gutter_gap", _spine_width() * 0.5)
			_fan_leaves[i].append(leaf)
		# One more sheet, for the leaf a landing page pushes out of the fan.
		var settle := MeshInstance3D.new()
		settle.name = "FanSettle%s" % ["R" if i == 1 else "L"]
		var settle_quad := QuadMesh.new()
		settle_quad.size = Vector2(_book_width, book_height)
		settle_quad.subdivide_width = subdiv.x
		settle_quad.subdivide_depth = subdiv.y
		settle.mesh = settle_quad
		_set_paper_aabb(settle, _book_width, book_height)
		settle.add_to_group("outline_exclude")
		settle.visible = false
		_fan_root.add_child(settle)
		var settle_mat := _ensure_paper_material(settle, false)
		settle_mat.set_shader_parameter("stack_layer", STACK_SETTLING)
		settle_mat.set_shader_parameter("spine_density", SPINE_DENSITY_REST)
		settle_mat.set_shader_parameter("spine_sign", 1.0 if i == 1 else -1.0)
		settle_mat.set_shader_parameter("flop_gutter_gap", _spine_width() * 0.5)
		_fan_settle[i] = settle


## Keep the leaves left on `dir`'s block lower than a page being turned off it,
## whose height is `sheet_z`. A sprung page comes down towards the block it lands
## on as it rolls (_descent), to 0.3 mm here, while the leaves it was taken from
## sat 0.45-0.9 mm up; the strip of it still lying on its own half by the spine
## went under the page it was uncovering. _seat_fan() puts them back when the
## layout is next laid out.
func _seat_fan_under(dir: int, sheet_z: float) -> void:
	var i := 1 if dir > 0 else 0
	var leaves: Array = _fan_leaves[i]
	var n := leaves.size()
	for k in n:
		var leaf: MeshInstance3D = leaves[k]
		var z := minf(_page_plane_z(dir) + FAN_LIFT * float(n - k),
			sheet_z - LEAF_Z_GAP - FAN_LIFT * float(k))
		if is_equal_approx(leaf.position.z, z):
			continue
		leaf.position.z = z
		if leaf.is_inside_tree():
			leaf.reset_physics_interpolation()
		var mat := leaf.get_surface_override_material(0) as ShaderMaterial
		mat.set_shader_parameter("flop_origin_z", z)


## Lay the loose leaves on their blocks, top sheet highest.
func _seat_fan() -> void:
	var stack_x := _book_width / 2.0 + _spine_width() / 2.0
	for i in 2:
		var dir := 1 if i == 1 else -1
		var leaves: Array = _fan_leaves[i]
		for k in leaves.size():
			var leaf: MeshInstance3D = leaves[k]
			leaf.position = Vector3(float(dir) * stack_x, 0.0,
				_page_plane_z(dir) + FAN_LIFT * float(leaves.size() - k))
			var mat := leaf.get_surface_override_material(0) as ShaderMaterial
			mat.set_shader_parameter("gutter_dive", _gutter_dive_for(_page_plane_z(dir)))
			mat.set_shader_parameter("flop_origin_z", leaf.position.z)


## Show the leaves that have peeled, hide the ones lying flat, and give each its
## own bend. How many are up decides which page the block underneath shows.
func _sync_fan(dir: int) -> void:
	var i := 1 if dir > 0 else 0
	var leaves: Array = _fan_leaves[i]
	if leaves.is_empty():
		return
	var far := _flop.params(-dir)
	var shown := 0
	for k in leaves.size():
		var leaf: MeshInstance3D = leaves[k]
		var peel := _flop.fan_delta(dir, k)
		leaf.visible = peel > (FAN_HIDE if leaf.visible else FAN_SHOW)
		if not leaf.visible:
			continue
		shown += 1
		var mat := leaf.get_surface_override_material(0) as ShaderMaterial
		mat.set_shader_parameter("flop_own", _flop.fan_params(dir, k))
		mat.set_shader_parameter("flop_far", far)
		mat.set_shader_parameter("stack_own", _flop.params(dir))
		mat.set_shader_parameter("stack_far", far)
	if shown == _fan_shown[i]:
		return
	_fan_shown[i] = shown
	# Mid-turn too: the page coming over presses the far side's leaves down
	# (_update_fan_lids), and the block under them must show the page they were
	# lifting off it. The turning side's top sheet is put back by the
	# _relay_turning_leaf() the refresh ends with.
	if _state == BookState.OPEN:
		_update_spread_textures()


## A sheet turned off a block is a lid on that block's loose leaves: they are
## UNDER it, and cannot peel up through it.
##
## The far side is not lidded: a page coming down there RESTS on the top loose
## leaf (BookFlop.ride_params) and lands as the new one (push_fan_leaf). Pressing
## them flat under it was tried first and looked wrong — a page lands on the one
## before it, wherever that is.
func _update_fan_lids() -> void:
	var lid := Vector2(INF, INF)
	var sheets: Array[MeshInstance3D] = []
	if _active_leaf != null:
		sheets.append(_active_leaf)
	for flight: Dictionary in _flights:
		if is_instance_valid(flight["leaf"]):
			sheets.append(flight["leaf"])
	for leaf in sheets:
		# On its own half a sheet hangs from where it was taken off the fan (its
		# own peel), so no leaf left under it may peel further than that. Over the
		# far half a sheet rests on the top loose leaf and follows it
		# (BookFlop.ride_params): held down from there as well, the leaf and the
		# page riding it would ratchet each other flat.
		var peel := _leaf_own_peel
		for flight: Dictionary in _flights:
			if flight["leaf"] == leaf:
				peel = float(flight.get("own_peel", 0.0))
		if not _flop.rest_on_fan:
			continue
		peel = maxf(peel - TURN_LID_MARGIN, 0.0)
		if leaf.position.x > 0.0:
			lid.y = minf(lid.y, peel)
		else:
			lid.x = minf(lid.x, peel)
	for pair: Array in [[-1, lid.x], [1, lid.y]]:
		var dir: int = pair[0]
		var angle: float = pair[1]
		if _flop.fan_lid(dir) == angle:
			continue
		var was_open := is_inf(_flop.fan_lid(dir))
		_flop.set_fan_lid(dir, angle)
		if was_open != is_inf(angle):
			print("[PDFBook] fan lid %s side: %s" % ["right" if dir > 0 else "left",
				"pressed under a turning page (%.1f deg)" % rad_to_deg(angle) if not is_inf(angle) else "lifted"])


## A page sheet's rest shape at (u, v): paper_rest_parts() in
## paper_rest.gdshaderinc (gutter + sag + lift), with the constants every page
## sheet is given.
static func _paper_rest_z(u: float, v: float, dive: float) -> float:
	var edge := absf(2.0 * v - 1.0)
	var t := clampf((u - 0.55) / 0.45, 0.0, 1.0)
	return -dive * exp(-u * REST_GUTTER_FALLOFF) \
		- REST_DROOP * (t * t * (3.0 - 2.0 * t)) \
		+ REST_BOW * sin(u * PI) + REST_EDGE_CURL * edge * edge * edge * u


static func _param_or(mat: ShaderMaterial, param: StringName, fallback: Variant) -> Variant:
	var value: Variant = mat.get_shader_parameter(param)
	return fallback if value == null else value


func _unhandled_input(event: InputEvent) -> void:
	# Desktop page turning: E = next page, Q = previous page.
	# Reuses RETRO_JOYPAD_R (E key) and RETRO_JOYPAD_L (Q key) actions.
	# Only fires when the book is held and not mid-turn. The page is animated
	# over (_play_turn); it jumps only if no leaf can be laid for that side.
	if _pages_locked or not is_picked_up() or _page_count == 0 or _turn_cooldown > 0.0:
		return
	var dir := 0
	if event.is_action_pressed("RETRO_JOYPAD_R"):
		dir = 1
	elif event.is_action_pressed("RETRO_JOYPAD_L"):
		dir = -1
	if dir == 0:
		return
	get_viewport().set_input_as_handled()
	if _grab_dir != 0 or _active_leaf != null:
		return
	if _launch_flight(dir):
		return
	# A cover moves the cover meshes, which only the single turn knows how to
	# do, so it waits until every sheet in the air has landed.
	if not _flights.is_empty():
		return
	if not _play_turn(dir, {}, KEY_TURN_TIME):
		if dir > 0:
			turn_page_forward()
		else:
			turn_page_backward()
	_turn_cooldown = KEY_TURN_TIME


## Show the page hints.
##
## The hints follow the trigger-grab zones, since that is how a page is turned.
## This used to run a quick-flip as well: the OTHER hand's grip near a held book
## turned the page. That grip is now the second hand taking hold of the book
## (pick_up), and the two cannot share a button — every two-handed grab flipped a
## page on the way in. The trigger drag does the same job with the same hand.
func _update_hints_and_detect_grip() -> void:
	_next_label.visible = false
	_prev_label.visible = false

	if _page_count == 0 or _grab_dir != 0:
		return

	if _grab_right and _grab_right.is_hovering():
		_next_label.visible = true
	if _grab_left and _grab_left.is_hovering():
		_prev_label.visible = true

	if not is_picked_up():
		return

	var holding_ctrl: XRController3D = get_picked_up_by_controller()
	if not holding_ctrl:
		return

	for ctrl: XRController3D in _controllers:
		if not ctrl or not ctrl.get_is_active() or ctrl == holding_ctrl:
			continue
		# A hand already holding something is not poking anything.
		if not PokeTip.is_poking(ctrl):
			continue

		var ctrl_pos_local: Vector3 = to_local(PokeTip.tip_of(ctrl))
		if absf(ctrl_pos_local.y) > book_height * 0.6:
			continue
		if absf(ctrl_pos_local.z) > 0.08:
			continue
		if absf(ctrl_pos_local.x) > _book_width + 0.05:
			continue

		var is_right := ctrl_pos_local.x > 0.0
		if is_right and _state != BookState.LAST_PAGE:
			_next_label.visible = true
		elif not is_right and _state != BookState.CLOSED:
			_prev_label.visible = true


# ── Utilities ─────────────────────────────────────────────────────────────────

## The page shown while its render is still on the way. It used to be a plain
## cream square — in a headset indistinguishable from a page that is simply
## blank — so it says what it is: an hourglass and "Loading page".
##
## Drawn ONCE per app, with the engine's own fallback font for the words and the
## project's icon font (fonts/SymbolsNerdFont, already shipped and licensed) for
## the glyph, so it brings in no new asset. Every book shares the one
## ImageTexture and the drawing is written into it IN PLACE: surfaces already
## wearing the plain version pick the drawing up, and _loading_texture keeps its
## identity, which callers compare against.
##
## Portrait, the shape of most manuals. A landscape page stretches it, which is
## tolerable for something on screen for a few frames.
const LOADING_SIZE := Vector2i(360, 504)
const LOADING_PAPER := Color(0.9, 0.9, 0.85)
const LOADING_INK := Color(0.36, 0.33, 0.30)
const LOADING_ICON := 0xF252          # nf-fa-hourglass_half
const SYMBOL_FONT := preload("res://fonts/SymbolsNerdFont-Regular.ttf")
static var _shared_loading: ImageTexture = null
static var _loading_drawn := false


func _create_loading_texture() -> void:
	if _shared_loading == null:
		var img := Image.create(LOADING_SIZE.x, LOADING_SIZE.y, false, Image.FORMAT_RGBA8)
		img.fill(LOADING_PAPER)
		_shared_loading = ImageTexture.create_from_image(img)
	_loading_texture = _shared_loading
	if not _loading_drawn:
		_loading_drawn = true
		_draw_loading_page.call_deferred()


## Render the icon and the words once in a SubViewport and copy the result into
## the shared texture. The dummy renderer hands back a correctly sized BLANK
## image, so under --headless there is nothing to draw and the plain page stands
## (and a SubViewport left updating would hang a headless run besides).
func _draw_loading_page() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var vp := SubViewport.new()
	vp.size = LOADING_SIZE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var paper := ColorRect.new()
	paper.color = LOADING_PAPER
	paper.size = Vector2(LOADING_SIZE)
	vp.add_child(paper)
	var icon := Label.new()
	icon.text = char(LOADING_ICON)
	icon.add_theme_font_override("font", SYMBOL_FONT)
	icon.add_theme_font_size_override("font_size", 132)
	icon.add_theme_color_override("font_color", LOADING_INK)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.position = Vector2(0, LOADING_SIZE.y * 0.22)
	icon.size = Vector2(LOADING_SIZE.x, LOADING_SIZE.y * 0.36)
	vp.add_child(icon)
	var words := Label.new()
	words.text = "Loading page"
	words.add_theme_font_size_override("font_size", 40)
	words.add_theme_color_override("font_color", LOADING_INK)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.position = Vector2(0, LOADING_SIZE.y * 0.62)
	words.size = Vector2(LOADING_SIZE.x, 60)
	vp.add_child(words)
	get_tree().root.add_child(vp)
	# One frame to lay the labels out, one to draw them.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != LOADING_SIZE:
		img.resize(LOADING_SIZE.x, LOADING_SIZE.y)
	_shared_loading.update(img)


## The page hints are one icon, not words: next is the glyph as drawn, prev the
## same glyph mirrored.
const HINT_ICON := 0xF15D6            # nf-md-book_open_page_variant_outline
const HINT_ICON_SIZE := 48


func _create_hint_labels() -> void:
	_next_label = _make_hint_label(false)
	_prev_label = _make_hint_label(true)


## A billboard keeps only the size of its node's scale, so a negative scale.x
## would not mirror it: the flip goes on the glyph, through the font. That flips
## it about its pen position, a whole advance left of where it was laid out, so
## the offset puts it back over the node.
func _make_hint_label(mirrored: bool) -> Label3D:
	var label := Label3D.new()
	label.text = char(HINT_ICON)
	if mirrored:
		var flipped := FontVariation.new()
		flipped.base_font = SYMBOL_FONT
		flipped.variation_transform = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2.ZERO)
		label.font = flipped
		label.offset.x = SYMBOL_FONT.get_char_size(HINT_ICON, HINT_ICON_SIZE).x
	else:
		label.font = SYMBOL_FONT
	label.font_size = HINT_ICON_SIZE
	label.pixel_size = 0.001
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1, 1, 1, 0.8)
	label.outline_modulate = Color(0, 0, 0, 0.6)
	label.outline_size = 4
	label.visible = false
	add_child(label)
	return label


## Pre-render pages near the current spread so they're ready before the user turns.
func _prefetch_nearby_pages() -> void:
	if _page_count == 0:
		return
	var window := _page_window()
	for i in range(window.x, window.y + 1):
		_get_page_texture(i)  # triggers background render if not cached


## The pages to keep rendered, first and last: the spread's prefetch, and as far
## as a tipped book can show — every loose leaf up, the leaf settling into the
## block and the page under it — from this spread AND the one a turn away. With
## only the prefetch, the block under a full fan asked for a page nobody had
## rendered and showed the loading sheet for a moment as a page landed (it was a
## blank sheet once, before the loading sheet existed).
func _page_window() -> Vector2i:
	var center := _current_leaf * 2
	var fan := FAN_LEAVES_DESKTOP if QualityManager.is_desktop() else FAN_LEAVES_QUEST
	var reach := 2 * (fan + 2) + 1
	var lo := mini(center - prefetch_pages, center + 1 - reach)
	var hi := maxi(center + prefetch_pages + 2, center + 2 + reach)
	return Vector2i(maxi(0, lo), mini(_page_count - 1, hi))


func _rebuild_highlight_overlays() -> void:
	for child in get_children():
		if child.has_method("rebuild_overlays"):
			child.rebuild_overlays()
			break


func _cleanup() -> void:
	_epub_generation += 1
	if _remote != null and is_instance_valid(ProgressSync):
		ProgressSync.book_flush(_remote)
	_remote = null
	if is_instance_valid(_epub_provider):
		_epub_provider.queue_free()
	_epub_provider = null
	_render_mutex.lock()
	if _renderer and _renderer.is_open():
		_renderer.close()
	_renderer = null
	_render_mutex.unlock()
	_cbz_entries.clear()
	_cbz_path = ""
	_spine_strip = null
	_cover_strip_image = null
	_texture_cache.clear()
	_pending_renders.clear()
	_upload_queue.clear()
	_despawn_active_leaf()
	_page_count = 0
	_leaf_count = 0
	_current_leaf = 0
	# Nothing left to hang. The next load lays the book out flat, and the tick
	# is re-armed the next time it is picked up.
	_flop.reset()
	_flop.configure(maxf(_book_width, 0.01), 0, 0, 0, 0, false)
	_room_rows.clear()
	_flop.patches.clear()
	_flop.fingers.clear()
	_sync_fan(-1)
	_sync_fan(1)
	set_physics_process(false)
	# No pages, nothing to grab — and the load that follows can fail, in which
	# case _layout_page_grabs() never runs to say so.
	if _grab_right != null:
		_grab_right.set_enabled(false)
		_grab_left.set_enabled(false)
	# A previous failure's message must not outlive the book it was about.
	net_set_download_status("")


## The folder this book's rendered pages are kept in (user://pdf_cache/...), or
## "" before one opened: OPTIONS > Storage leaves it alone while the book is here.
func page_cache_dir() -> String:
	return _cache_dir
