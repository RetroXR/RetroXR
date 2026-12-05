## MediaArtCache — one texture for each picture of a game, made the size it is
## drawn and compressed as the GPU holds it.
##
## A game's box art and labels were each their own texture, raw RGBA8 with
## mipmaps at the scan's full size: a PlayStation case's three joined panels are
## ~1300 x 680, 5 MiB, and the game on its tile in the menu (MenuTileStage) and
## the same game in the room each held their own. Nine PlayStation games standing
## on their tiles were ~100 MiB of textures on a desk (performance.md, "Memory
## census", 2026-12-03). So:
##
## - **Shared.** A picture is kept under a key (its source and how it was cut),
##   weakly: everything that draws it holds the one texture, and it goes when the
##   last of them does.
## - **Small for a picture.** A thing built for the menu (`picture`) is drawn a
##   few centimeters wide: its art is halved until its longest side is under
##   PICTURE_MAX. A full texture already made serves a picture too; a small one
##   never serves the room.
## - **Compressed** where the GPU takes a compressed format and this build can
##   write it: ETC2 on a Quest (the patched engine carries the encoder), S3TC on
##   a desk where the build has one (ModManager's thumbnails, the same rule). An
##   opaque picture is made RGB first, half the size of RGBA. Where there is no
##   encoder the picture stays as it was, and says so once.
##
## `finish` runs on a worker; `adopt` on the main thread. A texture keeps the
## size its picture had before it was cut, as meta `source_size`: a case's
## layout reads its scan's shape (GameCaseModel.apply_box_texture).
class_name MediaArtCache
extends RefCounted

## The longest side a picture's art is kept at, in pixels.
const PICTURE_MAX := 512
const SOURCE_SIZE := &"source_size"
const ALPHA := &"has_alpha"
const PICTURE := "@picture"
## Compressed formats that keep an alpha channel.
const ALPHA_FORMATS := [Image.FORMAT_DXT3, Image.FORMAT_DXT5, Image.FORMAT_ETC2_RGBA8, Image.FORMAT_ETC2_RGB8A1,
	Image.FORMAT_BPTC_RGBA, Image.FORMAT_ASTC_4x4, Image.FORMAT_ASTC_8x8]

static var _live: Dictionary = {}       # key -> WeakRef to the Texture2D
static var _lock := Mutex.new()
static var _mode := -2                  # -2 not decided, -1 none, else an Image.CompressMode
static var _mode_lock := Mutex.new()
## Off in a suite that must see the decoded pixels, and in the ship step (whose
## copies a Quest reads, so never a desk's S3TC).
static var compress := true
## Pictures `finish` has made and the time they took on their workers (a probe reads them).
static var made := 0
static var made_usec := 0


## The texture already made for `key`, or null. For a picture, the full one if
## there is one, else a picture's.
static func find(key: String, picture := false) -> Texture2D:
	if key.is_empty():
		return null
	var tex := _lookup(key)
	if tex == null and picture:
		tex = _lookup(key + PICTURE)
	return tex


static func _lookup(k: String) -> Texture2D:
	_lock.lock()
	var ref: WeakRef = _live.get(k)
	_lock.unlock()
	return null if ref == null else ref.get_ref() as Texture2D


## Worker side: make `img` what its texture should hold, in place (smaller for a
## picture, opaque as RGB, mipmapped, compressed). Returns the size it had
## before. Any thread.
static func finish(img: Image, picture: bool) -> Vector2i:
	if img == null or img.is_empty():
		return Vector2i.ZERO
	var size := img.get_size()
	if img.is_compressed():
		return size
	var t0 := Time.get_ticks_usec()
	if picture:
		var halved := false
		while maxi(img.get_width(), img.get_height()) > PICTURE_MAX and mini(img.get_width(), img.get_height()) >= 8:
			if img.has_mipmaps():
				img.clear_mipmaps()
			img.shrink_x2()
			halved = true
		if halved:
			img.clear_mipmaps()
	if img.get_format() == Image.FORMAT_RGBA8 and img.detect_alpha() == Image.ALPHA_NONE:
		img.convert(Image.FORMAT_RGB8)
	if not img.has_mipmaps():
		img.generate_mipmaps()
	var mode := compression_mode()
	if mode >= 0 and img.compress(mode, Image.COMPRESS_SOURCE_SRGB) != OK:
		print("[MediaArt] %dx%d could not be compressed (mode %d): kept as it is" % [img.get_width(), img.get_height(), mode])
	_lock.lock()
	made += 1
	made_usec += Time.get_ticks_usec() - t0
	_lock.unlock()
	return size


## Any thread: `img`, a flat picture drawn on a panel at its own size (a menu
## tile), compressed in place as `finish` would, but kept at its size and with
## no mipmaps (a panel never samples a smaller level). A size that is not a
## multiple of 4 is left as it is: the block formats need whole blocks.
static func compress_flat(img: Image) -> void:
	if img == null or img.is_empty() or img.is_compressed():
		return
	if img.get_width() % 4 != 0 or img.get_height() % 4 != 0:
		return
	if img.has_mipmaps():
		img.clear_mipmaps()
	if img.get_format() == Image.FORMAT_RGBA8 and img.detect_alpha() == Image.ALPHA_NONE:
		img.convert(Image.FORMAT_RGB8)
	var mode := compression_mode()
	if mode >= 0 and img.compress(mode, Image.COMPRESS_SOURCE_SRGB) != OK:
		print("[MediaArt] flat %dx%d could not be compressed (mode %d): kept as it is" % [img.get_width(), img.get_height(), mode])


## Main thread: the texture of `img` (made by `finish`) under `key`, kept for
## whoever asks next. One made under the same key meanwhile wins.
static func adopt(key: String, img: Image, source_size: Vector2i, picture: bool) -> Texture2D:
	if img == null or img.is_empty():
		return null
	var k := key + (PICTURE if picture else "")
	var have := _lookup(k)
	if have != null:
		return have
	var tex := ImageTexture.create_from_image(img)
	tex.set_meta(SOURCE_SIZE, source_size if source_size != Vector2i.ZERO else img.get_size())
	tex.set_meta(ALPHA, _has_alpha(img))
	if not key.is_empty():
		_lock.lock()
		_live[k] = weakref(tex)
		_lock.unlock()
	return tex


## Both halves: `img` finished on a worker (it is changed: hand over one nobody
## else draws from) and adopted under `key`. Returns at once with one already made.
static func make(tree: SceneTree, key: String, img: Image, picture: bool) -> Texture2D:
	var have := find(key, picture)
	if have != null or img == null or img.is_empty():
		return have
	var out := [Vector2i.ZERO]
	var task := WorkerThreadPool.add_task(func() -> void:
		out[0] = finish(img, picture), false, "media art")
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return adopt(key, img, out[0], picture)


## Does `tex` have see-through parts (a sticker cut to its silhouette)? Read from
## what it was made of: a compressed texture cannot be asked pixel by pixel, and
## reading any texture back from the GPU to ask costs a frame.
static func has_alpha(tex: Texture2D) -> bool:
	if tex == null:
		return false
	if tex.has_meta(ALPHA):
		return bool(tex.get_meta(ALPHA))
	var img := tex.get_image()
	return img != null and _has_alpha(img)


static func _has_alpha(img: Image) -> bool:
	if img.is_compressed():
		return img.get_format() in ALPHA_FORMATS
	return img.detect_alpha() != Image.ALPHA_NONE


## The size the picture had before it was cut, for a layout that reads its shape.
static func source_size(tex: Texture2D) -> Vector2i:
	if tex == null:
		return Vector2i.ZERO
	return tex.get_meta(SOURCE_SIZE, Vector2i(tex.get_width(), tex.get_height()))


## Forget `key` (both cuts): the picture behind it changed. Whoever draws the old
## texture keeps it until they are given another.
static func forget(key: String) -> void:
	_lock.lock()
	_live.erase(key)
	_live.erase(key + PICTURE)
	_lock.unlock()


## A key for pictures read from `paths`: the files, when each last changed and its size,
## so a picture scraped again is a new texture (a rewrite in the same second too). "" for none.
static func key_of(kind: String, paths: Array, cut := "") -> String:
	if paths.is_empty():
		return ""
	var parts := PackedStringArray([kind, cut])
	for p: Variant in paths:
		parts.append("%s#%d#%d" % [str(p), FileAccess.get_modified_time(str(p)), FileAccess.get_size(str(p))])
	return "|".join(parts)


## What this build compresses a picture to: ETC2 where the GPU takes it (a
## Quest), S3TC on a desk, -1 where it takes neither or the build has no
## encoder. Decided once, with a 4x4 trial. Both are etcpak's, on the CPU:
## project.godot turns `compress_with_gpu` off, because Betsy (Godot's GPU
## encoder for S3TC) makes a second Vulkan device on its first picture, and
## that stalled the main device's texture creation ~200 ms as a game list
## opened (performance.md, "Betsy"). A desktop template built without
## `etcpak_export_templates` has no encoder: pictures stay uncompressed.
static func compression_mode() -> int:
	_mode_lock.lock()
	if _mode == -2:
		_mode = -1
		var want := -1
		# What the GPU takes, not the build's tags: a desk's editor reports etc2 too.
		if RenderingServer.has_os_feature("etc2"):
			want = Image.COMPRESS_ETC2
		elif RenderingServer.has_os_feature("s3tc"):
			want = Image.COMPRESS_S3TC
		if want >= 0:
			if Image.create(4, 4, true, Image.FORMAT_RGB8).compress(want) == OK:
				_mode = want
				print("[MediaArt] box art and labels kept compressed (mode %d), %d px at most for a picture" % [want, PICTURE_MAX])
			else:
				print("[MediaArt] this build has no encoder for mode %d: box art and labels kept uncompressed" % want)
	var mode := _mode
	_mode_lock.unlock()
	return mode if compress else -1
