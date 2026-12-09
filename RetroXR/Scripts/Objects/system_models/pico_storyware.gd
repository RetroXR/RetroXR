## A Sega Pico Storyware book's pages and pictures, on the CARTRIDGE: built and painted when the cartridge is made
## (RetroCartridge._ready), so a book wears its pictures spawned in the room and on a menu tile, not only once a Pico
## has it. The Pico rigs the pages to turn (RetroSystemModelPico.pages_of) and nothing else.
##
## The pictures are PicoDrive's (page_art_files): <name>_0.png the cover, <name>_1 to _N the spreads (2:1), whose left
## half is the back of the page just turned and right half the front of the next. A book has as many turning leaves as
## it has spreads (most have five, some six): the leaf after the last spread lies flat as the last page, and any more
## are put away (limit). The cover picture is the cartridge's label (RetroCartridge.set_storyware_cover), in place of a
## scraped one.
class_name PicoStoryware
extends RefCounted

const SYSTEMID := "sega_pico"

## Pictures loaded ahead for a cartridge about to be made (the menu's tiles: MenuThumbBaker), by ROM path: taken once.
static var prepared := {}


## Pages and pictures for `cart`, once. A cartridge with no ROM has nothing printed and is left as it is.
static func dress(cart: Node3D) -> void:
	if cart == null or cart.has_meta("pico_dressed"):
		return
	var rom := str(cart.get("rom_path"))
	if rom.is_empty():
		return
	cart.set_meta("pico_dressed", true)
	if cart.find_child("PageHinge0", true, false) == null and not build_cards(cart):
		push_warning("[Pico] %s: no PageHinge0 in its model and no box body (CartridgeMesh) to lay card pages on" % rom.get_file())
	if prepared.has(rom):
		apply(cart, prepared[rom])
		prepared.erase(rom)
		return
	var cart_ref: WeakRef = weakref(cart)
	BackgroundTask.start(func() -> void:
		var book := load_book(rom)
		PicoStoryware._loaded.call_deferred(cart_ref, book), false, "pico storyware")


## Load `rom`'s pictures ahead, off this thread, for a cartridge about to be made: dress() then paints them at once.
static func prepare(rom: String) -> void:
	if rom.is_empty() or prepared.has(rom):
		return
	var box: Array = []
	var lock := Mutex.new()
	BackgroundTask.start(func() -> void:
		var book := load_book(rom)
		lock.lock()
		box.append(book)
		lock.unlock(), false, "pico storyware for a tile")
	var tree := Engine.get_main_loop() as SceneTree
	while true:
		lock.lock()
		var done := not box.is_empty()
		lock.unlock()
		if done:
			break
		await tree.process_frame
	prepared[rom] = box[0]


static func _loaded(cart_ref: WeakRef, book: Dictionary) -> void:
	var cart := cart_ref.get_ref() as Node3D
	if cart == null or not is_instance_valid(cart):
		return
	apply(cart, book)


## {"faces": face name -> Image, "spreads": the last spread's number (0: none)}. Reads files: off the main thread.
static func load_book(rom: String) -> Dictionary:
	var faces := {}
	var spreads := 0
	var files := page_art_files(rom)
	for n: int in files:
		var img := Image.load_from_file(files[n])
		if img == null or img.is_empty():
			push_warning("[Pico] Storyware page %d: %s did not load as an image, that page stays white" % [n, files[n]])
			continue
		print("[Pico] Storyware page %d loaded: %s (%dx%d)" % [n, str(files[n]).get_file(), img.get_width(), img.get_height()])
		if n == 0:
			faces["Cover"] = img
			continue
		spreads = maxi(spreads, n)
		var half := img.get_width() / 2
		faces["PageBack%d" % (n - 1)] = img.get_region(Rect2i(0, 0, half, img.get_height()))
		faces["PageFront%d" % n] = img.get_region(Rect2i(half, 0, img.get_width() - half, img.get_height()))
	for k: String in faces:
		(faces[k] as Image).generate_mipmaps()
	return {"faces": faces, "spreads": spreads}


## The pictures painted, the cover made the label, and the leaves the book does not have put away.
static func apply(cart: Node3D, book: Dictionary) -> void:
	var faces: Dictionary = book.get("faces", {})
	var spreads := int(book.get("spreads", 0))
	print("[Pico] %s: %s" % [str(cart.get("rom_path")).get_file(),
			"%d Storyware faces painted, %d spreads" % [faces.size(), spreads] if not faces.is_empty() \
			else "no Storyware pictures (the pages stay white, the label is the scraped one)"])
	if spreads > 0:
		cart.set_meta("pico_spreads", spreads)
	for k: String in faces:
		if k == "Cover":
			if cart.has_method("set_storyware_cover"):
				cart.call("set_storyware_cover", ImageTexture.create_from_image(faces[k]))
			continue
		var face := cart.find_child(k, true, false) as MeshInstance3D
		if face == null:
			print("[Pico] %s: no %s face for its picture" % [str(cart.get("rom_path")).get_file(), k])
			continue
		_paint(face, faces[k])
	limit(cart)


## A book of fewer spreads than the model has leaves: the leaf after the last spread lies flat and does not turn (its
## front is the last spread's right half), and the ones after it are put away. Applied again once the pages are rigged.
static func limit(cart: Node3D) -> void:
	var spreads := int(cart.get_meta("pico_spreads", 0))
	if spreads <= 0 or spreads >= RetroSystemModelPico.TURNING:
		return
	for j in range(spreads, RetroSystemModelPico.TURNING):
		var grab := cart.find_child("PageGrab%d" % j, true, false) as PicoPageHinge
		if grab != null:
			grab.fixed = true
		if j == spreads:
			continue
		var hinge := cart.find_child("PageHinge%d" % j, true, false) as Node3D
		if hinge != null:
			hinge.visible = false
		if grab != null:
			grab.collision_layer = 0
	if not cart.has_meta("pico_limited"):
		cart.set_meta("pico_limited", true)
		print("[Pico] %s: %d spreads, so %d turning leaves; leaf %d lies flat as the last page%s" % [
				str(cart.get("rom_path")).get_file(), spreads, spreads, spreads,
				", %d put away" % (RetroSystemModelPico.TURNING - 1 - spreads) if spreads < RetroSystemModelPico.TURNING - 1 else ""])


static func _paint(face: MeshInstance3D, img: Image) -> void:
	if face.mesh is BoxMesh:
		# A box spreads a texture over its six sides: the picture goes on a quad on its face.
		var box := face.mesh as BoxMesh
		var quad := QuadMesh.new()
		quad.size = Vector2(box.size.x, box.size.y)
		quad.material = box.material
		face.mesh = quad
	var source := face.get_active_material(0) as BaseMaterial3D
	var mat := source.duplicate() as BaseMaterial3D if source != null else StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_repeat = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.set_surface_override_material(0, mat)


# ── where the pictures are ─────────────────────────────────────────────────────

## A book's pictures, page number to file: <rom name>_<n>.png beside the ROM, or PicoDrive's older layout,
## a folder beside the ROMs (or in one below them) named for the title in the ROM's header: the longest
## <name>_<n>.png whose name begins that title, case and spacing aside, after the folder's alias.txt
## ("HEADER TITLE = picture name"). Reads files: call it off the main thread.
## Logs where it looked and what it took (from the worker thread: print is safe there).
static func page_art_files(rom: String) -> Dictionary:
	var stem := rom.get_file().get_basename().to_lower()
	var files := _numbered(rom.get_base_dir(), stem)
	if not files.is_empty():
		print("[Pico] Storyware for %s: %d pictures named for the ROM beside it (%s_<n>.png), pages %s" % [rom.get_file(), files.size(), stem, str(files.keys())])
		return files
	var titles := _header_titles(rom)
	if titles.is_empty():
		print("[Pico] Storyware for %s: no %s_<n>.png beside it, and no header title to look for a PicoDrive folder by: none" % [rom.get_file(), stem])
		return {}
	print("[Pico] Storyware for %s: no %s_<n>.png beside it; looking by its header titles %s in %s and its subfolders" % [rom.get_file(), stem, str(titles), rom.get_base_dir()])
	var picture := _picture()
	var dirs: Array[String] = [rom.get_base_dir()]
	for d in DirAccess.get_directories_at(rom.get_base_dir()):
		dirs.append(rom.get_base_dir().path_join(d))
	for dir in dirs:
		var names := {}
		for f in DirAccess.get_files_at(dir):
			var m := picture.search(f)
			if m != null:
				names[m.get_string(1).to_lower()] = true
		if names.is_empty():
			continue
		var alias := _aliases(dir.path_join("alias.txt"))
		for title: String in titles:
			var t: String = alias.get(title, title)
			var best := ""
			for n: String in names:
				if t.begins_with(n) and n.length() > best.length():
					best = n
			if not best.is_empty():
				var found := _numbered(dir, best)
				print("[Pico] Storyware for %s: '%s' in %s matches title '%s'%s: %d pictures, pages %s" % [rom.get_file(), best, dir, title,
						" (alias '%s')" % t if t != title else "", found.size(), str(found.keys())])
				return found
		print("[Pico] Storyware: %s has %d picture sets, none a title of %s starts with" % [dir, names.size(), rom.get_file()])
	print("[Pico] Storyware for %s: none found" % rom.get_file())
	return {}


## <name>_<page>.png, any case of png.
static func _picture() -> RegEx:
	return RegEx.create_from_string("^(.+)_[0-6][.][pP][nN][gG]$")


## <dir>/<stem>_<n>.png for each page that has one, matched without regard to case.
static func _numbered(dir: String, stem: String) -> Dictionary:
	var out := {}
	var picture := _picture()
	for f in DirAccess.get_files_at(dir):
		var m := picture.search(f)
		if m != null and m.get_string(1).to_lower() == stem:
			out[int(f.get_basename().get_slice("_", f.get_basename().get_slice_count("_") - 1))] = dir.path_join(f)
	return out


## The overseas then the domestic title in a Mega Drive header (0x150, 0x120), lower case, single-spaced.
static func _header_titles(rom: String) -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open(rom, FileAccess.READ)
	if f == null or f.get_length() < 0x180:
		return out
	f.seek(0x120)
	var h := f.get_buffer(0x60)
	for at in [0x30, 0x00]:
		var t := " ".join(h.slice(at, at + 0x30).get_string_from_ascii().to_lower().split(" ", false))
		if not t.is_empty() and not out.has(t):
			out.append(t)
	return out


static func _aliases(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	for line in f.get_as_text().split("\n"):
		line = line.strip_edges()
		if line.begins_with("#") or not line.contains("="):
			continue
		var k := " ".join(line.get_slice("=", 0).to_lower().split(" ", false))
		out[k] = " ".join(line.get_slice("=", 1).to_lower().split(" ", false))
	return out


# ── card pages on a box cartridge ─────────────────────────────────────────────

## Seven card pages on a box cartridge's face, laid out as a model's are (PageHinge<j> on the hinge line, its page out
## along +X, PageFront<j> and PageBack<j> its printed faces, the last page stuck down).
static func build_cards(cartridge: Node3D) -> bool:
	var body := cartridge.get_node_or_null("CartridgeMesh") as MeshInstance3D
	if body == null or not (body.mesh is BoxMesh):
		return false
	var s := (body.mesh as BoxMesh).size
	var card := StandardMaterial3D.new()
	card.albedo_color = Color(0.95, 0.94, 0.91)
	card.roughness = 0.6
	var face := StandardMaterial3D.new()
	face.albedo_color = Color.WHITE
	face.roughness = 0.55
	var size := RetroSystemModelPico.CARD_SIZE
	var t := RetroSystemModelPico.CARD_T
	var count := RetroSystemModelPico.PAGE_COUNT
	var turning := RetroSystemModelPico.TURNING
	var x_hinge := -s.x / 2.0 + RetroSystemModelPico.CARD_INSET + RetroSystemModelPico.CARD_HINGE
	var mid := size.x / 2.0 - RetroSystemModelPico.CARD_HINGE
	for j in count:
		var z := s.z / 2.0 + (count - 1 - j) * RetroSystemModelPico.CARD_PITCH + t / 2.0
		var holder: Node3D = cartridge
		var at := Vector3(x_hinge + mid, RetroSystemModelPico.CARD_Y, z)
		if j < turning:
			holder = Node3D.new()
			holder.name = "PageHinge%d" % j
			cartridge.add_child(holder)
			holder.position = Vector3(x_hinge, RetroSystemModelPico.CARD_Y, z)
			at = Vector3(mid, 0.0, 0.0)
		var sheet := MeshInstance3D.new()
		sheet.name = "Page%d" % j if j < turning else "Pages"
		var box := BoxMesh.new()
		box.size = Vector3(size.x, size.y, t)
		sheet.mesh = box
		sheet.material_override = card
		holder.add_child(sheet)
		sheet.position = at
		if j > 0:
			_card_face(holder, "PageFront%d" % j, at + Vector3(0, 0, t / 2.0 + 0.00005), false, face)
		if j < turning:
			_card_face(holder, "PageBack%d" % j, at - Vector3(0, 0, t / 2.0 + 0.00005), true, face)
	# The box's label and the title printed when there is no art sat on its face; the pages lie over it now, so they
	# go up onto the cover (RetroSystemModelPico._follow_cover turns them with it once a Pico rigs the pages).
	var lift := (count - 1) * RetroSystemModelPico.CARD_PITCH + t
	for node_name in ["LabelMesh", "GameLabel"]:
		var n := cartridge.get_node_or_null(node_name) as Node3D
		if n != null:
			n.position.z += lift
	# Kept on the cartridge: its sizing pass puts them back on the face on every drop, and adds this.
	cartridge.set_meta("pico_label_lift", lift)
	print("[Pico] %s: card pages built on its box body, its label lifted %.1f mm onto the cover" % [
			str(cartridge.get("rom_path")).get_file(), lift * 1000.0])
	return true


static func _card_face(holder: Node3D, node_name: String, at: Vector3, back: bool, mat: Material) -> void:
	var q := MeshInstance3D.new()
	q.name = node_name
	var quad := QuadMesh.new()
	quad.size = RetroSystemModelPico.CARD_SIZE
	quad.material = mat
	q.mesh = quad
	holder.add_child(q)
	# A back face reads upright from behind, as a turned page shows it.
	q.transform = Transform3D(Basis(Vector3.UP, PI) if back else Basis(), at)
