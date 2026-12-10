## SimplePdf — a minimal PDF writer: A5 pages of wrapped text in the base-14 fonts (Helvetica, Helvetica-Bold, Courier), boxes, bullets and
## one drawn figure (the open tower). Plain ASCII only. Enough for the game's own short documents (PcManual); not a general library.
##
## Wrapping uses a rough width per character class (no font files are read), set a little wide so a line never runs off the page.
class_name SimplePdf
extends RefCounted

const PAGE_W := 419.53
const PAGE_H := 595.28
const MARGIN := 38.0

var title := ""
var _pages: Array = []


func add_page(blocks: Array) -> void:
	_pages.append(blocks)


func to_bytes() -> PackedByteArray:
	# Objects: 1 catalog, 2 pages, 3-5 fonts, 6 info, then a page + its content stream each.
	var objects: Array[String] = []
	objects.append("<< /Type /Catalog /Pages 2 0 R >>")
	var kids := PackedStringArray()
	for i in _pages.size():
		kids.append("%d 0 R" % (7 + i * 2))
	objects.append("<< /Type /Pages /Kids [%s] /Count %d >>" % [" ".join(kids), _pages.size()])
	objects.append("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>")
	objects.append("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>")
	objects.append("<< /Type /Font /Subtype /Type1 /BaseFont /Courier-Bold /Encoding /WinAnsiEncoding >>")
	objects.append("<< /Title (%s) /Producer (RETRO XR) >>" % _esc(title))
	for i in _pages.size():
		var content := _page_content(_pages[i], i + 1)
		objects.append("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %.2f %.2f] /Resources << /Font << /F1 3 0 R /F2 4 0 R /F3 5 0 R >> >> /Contents %d 0 R >>" % [PAGE_W, PAGE_H, 8 + i * 2])
		objects.append("<< /Length %d >>\nstream\n%s\nendstream" % [content.to_utf8_buffer().size(), content])
	var out := PackedByteArray()
	out.append_array("%PDF-1.4\n".to_ascii_buffer())
	var offsets: Array[int] = []
	for i in objects.size():
		offsets.append(out.size())
		out.append_array(("%d 0 obj\n%s\nendobj\n" % [i + 1, objects[i]]).to_utf8_buffer())
	var xref := out.size()
	var tail := "xref\n0 %d\n0000000000 65535 f \n" % (objects.size() + 1)
	for off in offsets:
		tail += "%010d 00000 n \n" % off
	tail += "trailer\n<< /Size %d /Root 1 0 R /Info 6 0 R >>\nstartxref\n%d\n%%%%EOF\n" % [objects.size() + 1, xref]
	out.append_array(tail.to_ascii_buffer())
	return out


static func _esc(s: String) -> String:
	return s.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


## Width of a string in points at `size`, roughly.
static func text_width(s: String, size: float, mono := false) -> float:
	if mono:
		return float(s.length()) * size * 0.6
	var w := 0.0
	for i in s.length():
		var c := s.substr(i, 1)
		if c in "ilj.,;:'!|()[]/ ":
			w += 0.30
		elif c in "mwMW@%":
			w += 0.86
		elif c == c.to_upper() and c != c.to_lower():
			w += 0.70
		else:
			w += 0.55
	return w * size


static func wrap_text(s: String, size: float, width: float, mono := false) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in s.split(" "):
		var trial := word if line.is_empty() else line + " " + word
		if text_width(trial, size, mono) > width and not line.is_empty():
			lines.append(line)
			line = word
		else:
			line = trial
	if not line.is_empty():
		lines.append(line)
	return lines


func _page_content(blocks: Array, number: int) -> String:
	var c := ""
	var y := PAGE_H - MARGIN
	var width := PAGE_W - MARGIN * 2.0
	var n := 0
	for block: Array in blocks:
		var kind := str(block[0])
		var text := str(block[1])
		match kind:
			"title":
				y -= 40.0
				c += _text("F2", 30.0, MARGIN, y, text, Color(0.1, 0.1, 0.12))
				y -= 8.0
			"sub":
				y -= 22.0
				c += _text("F1", 16.0, MARGIN, y, text, Color(0.35, 0.35, 0.4))
				y -= 6.0
			"h1":
				y -= 12.0
				y -= 20.0
				c += _text("F2", 18.0, MARGIN, y, text, Color(0.1, 0.1, 0.12))
				c += "%.2f %.2f %.2f RG 1.2 w %.2f %.2f m %.2f %.2f l S\n" % [0.8, 0.5, 0.1, MARGIN, y - 5.0, MARGIN + 90.0, y - 5.0]
				y -= 12.0
				n = 0
			"h2":
				y -= 8.0
				y -= 13.0
				c += _text("F2", 11.5, MARGIN, y, text, Color(0.1, 0.1, 0.12))
				y -= 4.0
			"p":
				for line in wrap_text(text, 10.0, width):
					y -= 13.0
					c += _text("F1", 10.0, MARGIN, y, line, Color(0.12, 0.12, 0.14))
				y -= 6.0
			"b", "n":
				if kind == "n":
					n += 1
				var lead := "-" if kind == "b" else "%d." % n
				var lines := wrap_text(text, 10.0, width - 18.0)
				for i in lines.size():
					y -= 13.0
					if i == 0:
						c += _text("F2" if kind == "n" else "F1", 10.0, MARGIN + 2.0, y, lead, Color(0.7, 0.4, 0.05))
					c += _text("F1", 10.0, MARGIN + 18.0, y, lines[i], Color(0.12, 0.12, 0.14))
				y -= 4.0
			"mono":
				var lines2 := wrap_text(text, 10.0, width - 16.0, true)
				var h := float(lines2.size()) * 14.0 + 8.0
				c += "0.93 0.93 0.9 rg %.2f %.2f %.2f %.2f re f\n" % [MARGIN, y - h - 2.0, width, h]
				for line in lines2:
					y -= 14.0
					c += _text("F3", 10.0, MARGIN + 8.0, y - 2.0, line, Color(0.1, 0.1, 0.12))
				y -= 14.0
			"box":
				var lines3 := wrap_text(text, 10.0, width - 20.0)
				var hb := float(lines3.size()) * 13.0 + 14.0
				c += "0.96 0.93 0.86 rg %.2f %.2f %.2f %.2f re f\n0.8 0.5 0.1 RG 1 w %.2f %.2f %.2f %.2f re S\n" % [MARGIN, y - hb, width, hb, MARGIN, y - hb, width, hb]
				y -= 7.0
				for line in lines3:
					y -= 13.0
					c += _text("F1", 10.0, MARGIN + 10.0, y, line, Color(0.12, 0.12, 0.14))
				y -= 14.0
			"gap":
				y -= 16.0
			"figure":
				c += _figure_case(MARGIN, y - 150.0, width, 140.0)
				y -= 160.0
	c += _text("F1", 8.0, PAGE_W * 0.5 - 4.0, 22.0, str(number), Color(0.5, 0.5, 0.55))
	return c


func _text(font: String, size: float, x: float, y: float, text: String, color: Color) -> String:
	return "BT /%s %.1f Tf %.2f %.2f %.2f rg %.2f %.2f Td (%s) Tj ET\n" % [font, size, color.r, color.g, color.b, x, y, _esc(text)]


## The open tower seen from the front, its bays labelled.
func _figure_case(x: float, y: float, w: float, h: float) -> String:
	var c := "0.3 0.3 0.33 RG 1 w\n"
	var cw := w * 0.40
	c += "%.2f %.2f %.2f %.2f re S\n" % [x, y, cw, h]
	var bays := [["CD-ROM", 0.80, 0.14], ["5.25 inch floppy", 0.63, 0.12], ["Spare bay", 0.46, 0.14], ["3.5 inch floppy", 0.30, 0.10], ["Hard disks", 0.10, 0.14]]
	for bay: Array in bays:
		var by: float = y + h * float(bay[1])
		var bh: float = h * float(bay[2])
		c += "0.96 0.93 0.86 rg %.2f %.2f %.2f %.2f re B\n" % [x + 8.0, by, cw - 16.0, bh]
		c += _text("F1", 7.5, x + cw + 10.0, by + bh * 0.4, str(bay[0]), Color(0.12, 0.12, 0.14))
	c += _text("F1", 8.0, x, y - 11.0, "The case from the front", Color(0.4, 0.4, 0.45))
	return c
