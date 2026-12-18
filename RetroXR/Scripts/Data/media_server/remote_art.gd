## The pictures a carrier made from a server's item wears, written BESIDE its
## manifest so the object finds them as it finds a local file's (MediaLabelArt,
## MediaCaseArt: `Name.png`, `Name spine.png`, `Name back.png`).
##
## One table for both servers, a slot at a time; the first candidate the item has
## (and the server hands over) wins, and a slot with none writes NO file, so the
## object's own painted label (MediaLabelPainter) stands in and nothing is blank:
##
##   carrier   slot (sidecar)     Jellyfin candidates, in order            Subsonic
##   vhs       face   ``          Thumb > Backdrop with Logo laid on it    -
##                                > Primary on a painted ground
##   vhs       spine  ` spine`    Logo with the title beside it > Banner   -
##   dvd       front  ``          Box > Primary                            -
##   dvd       back   ` back`     BoxRear > Backdrop (darkened)            -
##   dvd       spine  ` spine`    Logo with the title beside it > Banner   -
##   dvd       disc   ` disc`     Disc > Backdrop with Logo in its ring    -
##                                > Primary (fills it) > Logo alone
##   cd, tape  front  ``          Primary                                  cover (coverArt)
##
## A spine with no picture of its own is `[LOGO]  Title` in a row, light on a dark ground (the case's
## spine turned to read down it; a tape's as it is). A cassette's side B shows side A, as a local tape
## with one picture does. A season or episode with no picture of its own wears its show's, and its
## Logo / Backdrop / Banner (a show's, never a season's) are the show's even when the season has a poster.
##
## TODO (out of scope now): a scraper (TMDB) would fill slots a library lacks; it
## plugs in at MediaLabelArt's header, ScrapeQueue._run_item and RomLibrary.scan_videos.
class_name RemoteArt
extends RefCounted

## A VHS face sticker is 78 x 46 mm.
const VHS_FACE_ASPECT := 78.0 / 46.0
const FACE_WIDTH := 1024
## How much of the backdrop's brightness a title laid over it keeps / a case's back keeps.
const FACE_DIM := 0.55
const BACK_DIM := 0.45
const LOGO_SHARE := 0.62


## What the pictures written beside a manifest look like, bumped when how they are made changes: a manifest's
## art is written once and then kept, so a carrier made by an older layout would wear it for ever. Written beside
## the manifest as `Name.artv`; a different or missing one writes every slot again.
const ART_VERSION := 4
## The sidecar a DVD's disc face is written as (`Name disc.png`), read by DVDDisc.
const DISC_SUFFIX := " disc"
## A disc face is this many px square.
const DISC_SIDE := 1024
## A spine is this many px along its length (its width follows the case's or the tape's).
const SPINE_LONG := 1024
## A keep case's spine is 14 mm of 183 (GameCaseModel's contract), laid out as (long, short) mm.
const DVD_SPINE_MM := Vector2(183.0, 14.0)

## A list's cover is this wide at most.
const THUMB_WIDTH := 256


## The slots for a carrier kind: [{suffix, candidates: [type, ...]}] in order.
## `candidates` are Jellyfin image types (Subsonic's one slot ignores them and takes its cover).
static func slots(kind: String) -> Array[Dictionary]:
	match kind:
		MediaSplitter.VHS:
			return [
				{"suffix": "", "candidates": ["Thumb", "Backdrop+Logo", "Primary"]},
				{"suffix": " spine", "candidates": ["Logo", "Banner"]},
			]
		MediaSplitter.DVD:
			return [
				{"suffix": "", "candidates": ["Box", "Primary"]},
				{"suffix": " back", "candidates": ["BoxRear", "Backdrop"]},
				{"suffix": " spine", "candidates": ["Logo", "Banner"]},
				{"suffix": DISC_SUFFIX, "candidates": ["Disc", "Backdrop+Logo", "Primary", "Logo"]},
			]
	return [{"suffix": "", "candidates": ["Primary"]}]


## The item whose pictures stand for `item`: itself, or the show for a season or
## episode that has no Primary of its own. {id, art}.
static func source_of(item: Dictionary) -> Dictionary:
	var art: Dictionary = item.get("art", {})
	if not art.has("Primary") and not art.has("cover") and item.get("series") is Dictionary:
		var show: Dictionary = item.series
		if not str(show.get("id", "")).is_empty():
			return {"id": str(show.id), "art": show.get("art", {})}
	return {"id": str(item.get("id", "")), "art": art}


## The candidates `art` has, in order. "Backdrop+Logo" needs both.
static func present(art: Dictionary, candidates: Array) -> Array[String]:
	var out: Array[String] = []
	for type: Variant in candidates:
		var wanted := str(type)
		var ok := true
		for part: String in wanted.split("+"):
			if not art.has(part):
				ok = false
		if ok:
			out.append(wanted)
	return out


## The first of `candidates` that `art` has, "" for none.
static func pick(art: Dictionary, candidates: Array) -> String:
	var found := present(art, candidates)
	return found[0] if not found.is_empty() else ""


## Coroutine. Write every slot of `kind` that the server can fill, beside
## `manifest`; returns the files written. Already-written files are left, so the
## same carrier asked twice costs nothing. `host` parents the HTTP requests.
static func write_sidecars(host: Node, kind: String, item: Dictionary, manifest: String, title := "",
		caption := PackedStringArray()) -> Array[String]:
	var written: Array[String] = []
	var marker := manifest.get_basename() + ".artv"
	var current := FileAccess.file_exists(marker) and FileAccess.get_file_as_string(marker).strip_edges() == str(ART_VERSION)
	if not current:
		print("[RemoteArt] %s: pictures made by another layout (or none yet), written again" % manifest.get_file())
	var src := source_of(item)
	var art: Dictionary = (src.art as Dictionary).duplicate()
	# Which item each picture is of: a show's Logo, Backdrop and Banner stand in for a season's or an episode's.
	var owners := {}
	for type: Variant in art:
		owners[type] = str(src.id)
	var show: Dictionary = item.get("series", {}) if item.get("series") is Dictionary else {}
	if str(item.get("server", "")) != "subsonic" and not str(show.get("id", "")).is_empty() and str(show.id) != str(src.id):
		for type: Variant in (show.get("art", {}) as Dictionary):
			if not art.has(type):
				art[type] = (show.art as Dictionary)[type]
				owners[type] = str(show.id)
	for slot: Dictionary in slots(kind):
		var target := RemoteMedia.sidecar_path(manifest, str(slot.suffix))
		if current and FileAccess.file_exists(target):
			written.append(target)
			continue
		var image: Image = null
		if str(item.get("server", "")) == "subsonic":
			if art.has("cover"):
				image = await _fetch_cover(host, str(art.cover))
		else:
			# The next candidate when the server will not hand one over.
			for type: String in present(art, slot.candidates):
				image = await _jellyfin_image(host, owners, art, type, kind, str(slot.suffix), title, caption)
				if image != null:
					break
		if image == null:
			print("[RemoteArt] %s: no picture for '%s' slot of %s (the painted label stands in)" % [
				item.get("title", "?"), slot.suffix.strip_edges(), kind])
			# What an older layout wrote for this slot is not this one's: it would stay, stretched.
			if not current and FileAccess.file_exists(target):
				DirAccess.remove_absolute(target)
			continue
		if image.save_png(target) == OK:
			written.append(target)
		else:
			push_warning("[RemoteArt] could not write %s" % target)
	var stamp := FileAccess.open(marker, FileAccess.WRITE)
	if stamp != null:
		stamp.store_string(str(ART_VERSION))
		stamp.close()
	return written


## A small cover for a list row: the item's Primary (a Subsonic server's coverArt), kept on disk
## under a name made from the item's id and picture tag so a changed cover is a new file. Null
## when the item has none or the server will not give it. Coroutine.
static func fetch_thumb(host: Node, item: Dictionary) -> Image:
	var src := source_of(item)
	var art: Dictionary = src.art
	var subsonic := str(item.get("server", "")) == "subsonic"
	var ref := str(art.get("cover", "")) if subsonic else str(art.get("Primary", ""))
	if ref.is_empty():
		return null
	var file := RemoteMedia.root().path_join("covers").path_join("%s_%s.png" % [
		"subsonic" if subsonic else "jellyfin", ("%s_%s" % [src.id, ref]).md5_text().left(16)])
	if FileAccess.file_exists(file):
		var cached := Image.load_from_file(file)
		if cached != null and not cached.is_empty():
			return cached
	var image: Image = null
	if subsonic:
		var tmp := _tmp_path()
		var res: Dictionary = await SubsonicClient.download(host, RemoteMedia.subsonic_config(), "getCoverArt",
			{"id": ref, "size": THUMB_WIDTH}, tmp)
		image = _take(tmp, res)
	else:
		var tmp := _tmp_path()
		var res: Dictionary = await JellyfinClient.download(host, RemoteMedia.jellyfin_config(),
			JellyfinClient.image_endpoint(str(src.id), "Primary", ref, THUMB_WIDTH), tmp)
		image = _take(tmp, res)
	if image == null:
		return null
	if image.get_width() > THUMB_WIDTH:
		image.resize(THUMB_WIDTH, maxi(1, image.get_height() * THUMB_WIDTH / image.get_width()), Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	image.save_png(file)
	return image


## One Jellyfin picture, or the face made of two. Null when the server has none. `owners` says which item each
## picture type is of (a season's own poster, its show's logo).
static func _jellyfin_image(host: Node, owners: Dictionary, art: Dictionary, type: String, kind: String,
		suffix: String, title: String, caption := PackedStringArray()) -> Image:
	var cfg := RemoteMedia.jellyfin_config()
	var fetch := func(part: String) -> Image:
		return await _jellyfin_fetch(host, cfg, str(owners.get(part, "")), part, str(art.get(part, "")))
	if suffix == DISC_SUFFIX:
		match type:
			"Backdrop+Logo":
				var back: Image = await fetch.call("Backdrop")
				var logo: Image = await fetch.call("Logo")
				return disc_from(back, logo, await MediaLabelPainter.disc_caption(host, caption, DISC_SIDE))
			"Logo":
				return disc_from(null, await fetch.call("Logo"), await MediaLabelPainter.disc_caption(host, caption, DISC_SIDE))
		var plate: Image = await fetch.call(type)
		# The server's own disc print says what it says; a cover is cut square to carry the caption.
		if plate == null or type == "Disc" or caption.is_empty():
			return plate
		return disc_from(null, null, await MediaLabelPainter.disc_caption(host, caption, DISC_SIDE), plate)
	if type == "Backdrop+Logo":
		var back2: Image = await fetch.call("Backdrop")
		var logo2: Image = await fetch.call("Logo")
		return face_from(back2, logo2)
	if suffix == " spine" and type in ["Logo", "Banner"]:
		var strip: Image = await fetch.call(type)
		if strip == null:
			return null
		return await spine_from(host, kind, title, strip if type == "Logo" else null, strip if type == "Banner" else null)
	var image: Image = await fetch.call(type)
	if image == null:
		return null
	if type == "Backdrop" and suffix == " back":
		dim(image, BACK_DIM)
	elif type == "Primary" and kind == MediaSplitter.VHS and suffix == "":
		return face_from(null, null, image)
	return image


## Pictures fetched during one `RemoteCarriers.build`, by server, item, type and tag (null = the server had none): a show's
## logo and backdrop are the same for every disc of a series, and a type it lacks is the same 404 every time. Asked for
## once, not once a disc (Adventure Time's five discs were some forty requests, over a home server's uplink). Held as
## decoded images, so few; `forget_fetched` lets them go at the end of the build.
static var _fetched := {}
const FETCH_KEEP := 8


static func forget_fetched() -> void:
	_fetched.clear()


static func _remember(key: String, image: Image) -> void:
	if _fetched.size() >= FETCH_KEEP:
		_fetched.erase(_fetched.keys()[0])
	_fetched[key] = image


static func _jellyfin_fetch(host: Node, cfg: JellyfinConfig, id: String, type: String, tag: String) -> Image:
	if id.is_empty():
		return null
	var key := "jellyfin|%s|%s|%s" % [id, type, tag]
	if _fetched.has(key):
		var held: Image = _fetched[key]
		return held.duplicate() if held != null else null
	var started := Time.get_ticks_msec()
	var tmp := _tmp_path()
	var res: Dictionary = await JellyfinClient.download(host, cfg, JellyfinClient.image_endpoint(id, type, tag), tmp)
	var image := _take(tmp, res)
	print("[RemoteArt] jellyfin %s of %s: %s in %d ms" % [type, id, "%d x %d" % [image.get_width(), image.get_height()] if image != null else "none", Time.get_ticks_msec() - started])
	# A picture the server does not have stays missing; a request that failed (the network, a timeout) is asked again.
	if image != null or int(res.get("code", 0)) == 404:
		_remember(key, image)
	return image.duplicate() if image != null else null


## A spine of `[LOGO]  Title` (or a banner, which already says it) for a case or a tape of `kind`: the row laid flat,
## and for a DVD's keep case turned a quarter clockwise so it reads down the spine, the logo at the top. Null when
## nothing could be drawn.
static func spine_from(host: Node, kind: String, title: String, logo: Image, banner: Image) -> Image:
	var turned := kind == MediaSplitter.DVD
	var mm := DVD_SPINE_MM if turned else MediaLabelPainter.VHS_SPINE_MM
	var size := Vector2i(SPINE_LONG, maxi(16, roundi(SPINE_LONG * mm.y / mm.x)))
	var strip: Image
	if banner != null:
		strip = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		_cover(strip, banner)
	else:
		strip = await MediaLabelPainter.spine_strip(host, title, logo, size)
	if strip == null:
		return null
	if turned:
		strip.rotate_90(CLOCKWISE)
	return strip


## A disc face (square) from a backdrop that fills it, darkened, and a logo in the printed ring's top band (the
## hub is not printed, so a logo in the middle would be cut by it); either may be null, and both null is null.
static func disc_from(backdrop: Image, logo: Image, caption: Image = null, cover: Image = null) -> Image:
	if backdrop == null and logo == null and cover == null:
		return null
	var out := Image.create(DISC_SIDE, DISC_SIDE, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.07, 0.07, 0.09))
	if cover != null:
		_cover(out, cover)
	if backdrop != null:
		_cover(out, backdrop)
		dim(out, FACE_DIM)
	if logo != null:
		# A box 44% wide and 17% high centred on x, from 11% down: clear of the hub and inside the rim.
		var bw := int(DISC_SIDE * 0.44)
		var bh := int(DISC_SIDE * 0.17)
		var lw := bw
		var lh := int(round(float(logo.get_height()) * lw / maxf(1.0, float(logo.get_width()))))
		if lh > bh:
			lh = bh
			lw = int(round(float(logo.get_width()) * lh / maxf(1.0, float(logo.get_height()))))
		logo.resize(maxi(1, lw), maxi(1, lh), Image.INTERPOLATE_LANCZOS)
		out.blend_rect(logo, Rect2i(0, 0, lw, lh),
			Vector2i((DISC_SIDE - lw) / 2, int(DISC_SIDE * 0.11) + (bh - lh) / 2))
	# The caption (what the disc holds) sits in the bottom band, centred, clear of the rim.
	if caption != null and not caption.is_empty():
		out.blend_rect(caption, Rect2i(Vector2i.ZERO, caption.get_size()),
			Vector2i((DISC_SIDE - caption.get_width()) / 2, int(DISC_SIDE * 0.88) - caption.get_height()))
	return out


## `src` scaled to cover `dst` and cropped to its middle, drawn over all of it.
static func _cover(dst: Image, src: Image) -> void:
	var w := dst.get_width()
	var h := dst.get_height()
	var scale := maxf(float(w) / src.get_width(), float(h) / src.get_height())
	src.resize(maxi(w, int(ceil(src.get_width() * scale))), maxi(h, int(ceil(src.get_height() * scale))),
		Image.INTERPOLATE_LANCZOS)
	dst.blit_rect(src, Rect2i((src.get_width() - w) / 2, (src.get_height() - h) / 2, w, h), Vector2i.ZERO)


static func _fetch_cover(host: Node, cover_id: String) -> Image:
	var key := "subsonic|cover|" + cover_id
	if _fetched.has(key):
		var held: Image = _fetched[key]
		return held.duplicate() if held != null else null
	var started := Time.get_ticks_msec()
	var cfg := RemoteMedia.subsonic_config()
	var tmp := _tmp_path()
	var res: Dictionary = await SubsonicClient.download(host, cfg, "getCoverArt",
		{"id": cover_id, "size": JellyfinClient.IMAGE_WIDTH}, tmp)
	var image := _take(tmp, res)
	print("[RemoteArt] subsonic cover %s: %s in %d ms" % [cover_id, "%d x %d" % [image.get_width(), image.get_height()] if image != null else "none", Time.get_ticks_msec() - started])
	if image != null or int(res.get("code", 0)) == 404:
		_remember(key, image)
	return image.duplicate() if image != null else null


static func _tmp_path() -> String:
	DirAccess.make_dir_recursive_absolute(RemoteMedia.root().path_join("tmp"))
	return RemoteMedia.root().path_join("tmp").path_join("%d_%d.bin" % [Time.get_ticks_usec(), randi()])


## The image a download left at `tmp` (and the file removed), whatever format it
## is: the server's bytes are sniffed, never trusted to match a name.
static func _take(tmp: String, res: Dictionary) -> Image:
	if not res.ok:
		return null
	var bytes := FileAccess.get_file_as_bytes(tmp)
	DirAccess.remove_absolute(tmp)
	return decode(bytes)


## An image from PNG, JPEG or WebP bytes; null for anything else (an HTML error page).
static func decode(bytes: PackedByteArray) -> Image:
	if bytes.size() < 12:
		return null
	var image := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0x89 and bytes[1] == 0x50:
		err = image.load_png_from_buffer(bytes)
	elif bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = image.load_jpg_from_buffer(bytes)
	elif bytes[0] == 0x52 and bytes[1] == 0x49 and bytes[8] == 0x57:
		err = image.load_webp_from_buffer(bytes)
	if err != OK or image.is_empty():
		return null
	# MediaLabelArt keeps at most MAX_SIDE; an RGBA8 image saves and reads back as is.
	image.convert(Image.FORMAT_RGBA8)
	return image


## Darken `image` in place (a backdrop must not fight the title laid over it).
## adjust_bcs's brightness is that multiply, done natively, alpha untouched: the
## per-pixel GDScript loop it replaces took 85 ms for 1024 x 1024 on a desktop,
## on the main thread, once per disc face and case back (within one level per byte).
static func dim(image: Image, factor: float) -> void:
	image.adjust_bcs(factor, 1.0, 1.0)


## A VHS face (78 x 46 mm) from a backdrop with a logo laid over its middle, or
## from a poster on a painted ground (`poster` given). Null with nothing to draw.
static func face_from(backdrop: Image, logo: Image, poster: Image = null) -> Image:
	var w := FACE_WIDTH
	var h := int(round(w / VHS_FACE_ASPECT))
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	if poster != null:
		out.fill(Color(0.08, 0.08, 0.1))
		var ph := h - 40
		var pw := int(round(float(poster.get_width()) * ph / maxf(1.0, float(poster.get_height()))))
		poster.resize(maxi(1, pw), ph, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(poster, Rect2i(0, 0, pw, ph), Vector2i((w - pw) / 2, 20))
		return out
	if backdrop == null:
		return null
	# Cover the sticker: scale to fill, crop the middle.
	var scale := maxf(float(w) / backdrop.get_width(), float(h) / backdrop.get_height())
	backdrop.resize(maxi(w, int(ceil(backdrop.get_width() * scale))),
		maxi(h, int(ceil(backdrop.get_height() * scale))), Image.INTERPOLATE_LANCZOS)
	var crop := Vector2i((backdrop.get_width() - w) / 2, (backdrop.get_height() - h) / 2)
	out.blit_rect(backdrop, Rect2i(crop.x, crop.y, w, h), Vector2i.ZERO)
	dim(out, FACE_DIM)
	if logo != null:
		var lw := int(w * LOGO_SHARE)
		var lh := int(round(float(logo.get_height()) * lw / maxf(1.0, float(logo.get_width()))))
		if lh > int(h * 0.7):
			lh = int(h * 0.7)
			lw = int(round(float(logo.get_width()) * lh / maxf(1.0, float(logo.get_height()))))
		logo.resize(maxi(1, lw), maxi(1, lh), Image.INTERPOLATE_LANCZOS)
		out.blend_rect(logo, Rect2i(0, 0, lw, lh), Vector2i((w - lw) / 2, (h - lh) / 2))
	return out
