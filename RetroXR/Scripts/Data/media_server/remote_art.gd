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
##   vhs       spine  ` spine`    Logo > Banner                            -
##   dvd       front  ``          Box > Primary                            -
##   dvd       back   ` back`     BoxRear > Backdrop (darkened)            -
##   dvd       spine  ` spine`    Logo > Banner                            -
##   cd, tape  front  ``          Primary                                  cover (coverArt)
##
## A cassette's side B shows side A, as a local tape with one picture does, and a
## DVD's disc face has no picture code today (Jellyfin's `Disc` is unused).
## A season or episode with no picture of its own wears its show's.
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
static func write_sidecars(host: Node, kind: String, item: Dictionary, manifest: String) -> Array[String]:
	var written: Array[String] = []
	var src := source_of(item)
	var art: Dictionary = src.art
	for slot: Dictionary in slots(kind):
		var target := RemoteMedia.sidecar_path(manifest, str(slot.suffix))
		if FileAccess.file_exists(target):
			written.append(target)
			continue
		var image: Image = null
		if str(item.get("server", "")) == "subsonic":
			if art.has("cover"):
				image = await _fetch_cover(host, str(art.cover))
		else:
			# The next candidate when the server will not hand one over.
			for type: String in present(art, slot.candidates):
				image = await _jellyfin_image(host, str(src.id), art, type, kind, str(slot.suffix))
				if image != null:
					break
		if image == null:
			print("[RemoteArt] %s: no picture for '%s' slot of %s (the painted label stands in)" % [
				item.get("title", "?"), slot.suffix.strip_edges(), kind])
			continue
		if image.save_png(target) == OK:
			written.append(target)
		else:
			push_warning("[RemoteArt] could not write %s" % target)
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
	var file := RemoteMedia.ROOT.path_join("covers").path_join("%s_%s.png" % [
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


## One Jellyfin picture, or the face made of two. Null when the server has none.
static func _jellyfin_image(host: Node, id: String, art: Dictionary, type: String, kind: String,
		suffix: String) -> Image:
	var cfg := RemoteMedia.jellyfin_config()
	if type == "Backdrop+Logo":
		var back := await _jellyfin_fetch(host, cfg, id, "Backdrop", str(art.Backdrop))
		var logo := await _jellyfin_fetch(host, cfg, id, "Logo", str(art.Logo))
		return face_from(back, logo)
	var image := await _jellyfin_fetch(host, cfg, id, type, str(art.get(type, "")))
	if image == null:
		return null
	if type == "Backdrop" and suffix == " back":
		dim(image, BACK_DIM)
	elif type == "Primary" and kind == MediaSplitter.VHS and suffix == "":
		return face_from(null, null, image)
	return image


static func _jellyfin_fetch(host: Node, cfg: JellyfinConfig, id: String, type: String, tag: String) -> Image:
	var tmp := _tmp_path()
	var res: Dictionary = await JellyfinClient.download(host, cfg, JellyfinClient.image_endpoint(id, type, tag), tmp)
	return _take(tmp, res)


static func _fetch_cover(host: Node, cover_id: String) -> Image:
	var cfg := RemoteMedia.subsonic_config()
	var tmp := _tmp_path()
	var res: Dictionary = await SubsonicClient.download(host, cfg, "getCoverArt",
		{"id": cover_id, "size": JellyfinClient.IMAGE_WIDTH}, tmp)
	return _take(tmp, res)


static func _tmp_path() -> String:
	DirAccess.make_dir_recursive_absolute(RemoteMedia.ROOT.path_join("tmp"))
	return RemoteMedia.ROOT.path_join("tmp").path_join("%d_%d.bin" % [Time.get_ticks_usec(), randi()])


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
static func dim(image: Image, factor: float) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			image.set_pixel(x, y, Color(c.r * factor, c.g * factor, c.b * factor, c.a))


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
