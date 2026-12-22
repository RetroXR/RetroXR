## ReStellaSjis -- Shift-JIS text for the BS-X broadcast, byte for byte what the reStella View Go exporter writes.
##
## The BS-X BIOS reads every string of the broadcast (welcome message, folder names, file names, the residents' and
## programmes' dialogue) as Shift-JIS, and Godot has no Shift-JIS encoder. This is a pure one, built on the table
## Tools/gen/gen_restella_sjis_table.py generates (ReStellaSjisTable: the WHATWG Shift_JIS index, exactly what
## golang.org/x/text's japanese.ShiftJIS accepts). It is the port of three functions of client/internal/bsx/export.go:
##
##   encode    `SJIS`: newlines become CR (what the BS-X expects), ASCII is itself, a character the table has not got
##             is the ASCII SUB byte 0x1A (Go's encoding.ReplaceUnsupported).
##   cut       `Cut`: the longest prefix whose encoding fits a byte limit (folder name 20, descriptions 254, ...).
##   dialogue  `Dialogue`: wraps Latin words and Japanese glyphs at 32 bytes a line inside a byte limit, the way the
##             BS-X dialogue box shows them.
##
## No file, no node: restella_tests drives it directly and checks it against the Go exporter's own output.
class_name ReStellaSjis
extends RefCounted

## What Go writes for a character Shift-JIS has not got (encoding.ASCIISub).
const SUB := 0x1A
## Text box geometry of the BS-X BIOS in Shift-JIS cells (one per byte), measured with the real BIOS (Go bsx
## LineWidth/DescWidth/NameWidth/BoxLines, 1db26bb):
## LINE_WIDTH: a building's folder message in the door box on the town map and the Transfer Device box, 32 columns,
## BOX_LINES lines and NO paging; a person's dialogue box is as wide but pages with A. DESC_WIDTH: a file description
## beside the mugshot inside a building, 25 columns hard-wrapped mid-word by the BIOS, kept to one page of BOX_LINES.
## NAME_WIDTH: the folder name label inside a building, 20 columns drawn from the left border.
const LINE_WIDTH := 32
const DESC_WIDTH := 25
const NAME_WIDTH := 20
const BOX_LINES := 3

static var _codes: Dictionary = {}


## The table as {unicode: code}, built once from ReStellaSjisTable.
static func _table() -> Dictionary:
	if _codes.is_empty():
		var chars: String = ReStellaSjisTable.CHARS
		var codes: String = ReStellaSjisTable.CODES
		for i in chars.length():
			_codes[chars.unicode_at(i)] = codes.substr(i * 4, 4).hex_to_int()
	return _codes


## The Shift-JIS bytes of `text`, with CRLF and LF turned into CR.
static func encode(text: String) -> PackedByteArray:
	var s := text.replace("\r\n", "\r").replace("\n", "\r")
	var table := _table()
	var out := PackedByteArray()
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 0x80:
			out.append(c)
		elif table.has(c):
			var code: int = table[c]
			if code > 0xFF:
				out.append(code >> 8)
			out.append(code & 0xFF)
		else:
			out.append(SUB)
	return out


## How many bytes `text` takes in Shift-JIS.
static func byte_len(text: String) -> int:
	return encode(text).size()


## The longest start of `text` whose Shift-JIS encoding is at most `limit` bytes (Go `Cut`).
static func cut(text: String, limit: int) -> String:
	var used := 0
	var n := 0
	for i in text.length():
		var w := byte_len(text[i])
		if used + w > limit:
			break
		used += w
		n += 1
	return text.substr(0, n)


## `text` wrapped for the BS-X dialogue box (Go `Dialogue`): words separated by spaces, a Japanese glyph (anything two
## bytes wide) a word of its own with no space before it, a new line when a line would pass LINE_WIDTH, paragraphs
## kept, and the whole at most `limit` bytes. A Latin word wider than a line ends the text there, as in Go. Leading
## spaces of a paragraph (ASCII or full-width, e.g. a `margin` indent) are kept and count toward the line width.
static func dialogue(text: String, limit: int) -> String:
	return _wrap(text, limit, "", true, LINE_WIDTH)


## The indent `margin` puts before every line (Go MarginIndent, ef276ae): a full-width space for text with Japanese
## glyphs, else one ASCII space. The BIOS text boxes have no inner padding, so it detaches the text from the border.
static func margin_indent(text: String) -> String:
	return "\u3000" if _wide(text) else " "


## Whether `text` holds a Japanese glyph (anything two bytes wide in Shift-JIS).
static func _wide(text: String) -> bool:
	for i in text.length():
		if byte_len(text[i]) > 1:
			return true
	return false


## `text` wrapped like `dialogue` at LINE_WIDTH with every line starting with margin_indent(text), all within `limit`
## bytes (Go Margin). Blank text stays "".
static func margin(text: String, limit: int) -> String:
	return margin_box(text, limit, LINE_WIDTH, 0)


## `margin` for a box `width` columns wide showing `lines` lines (0 = no limit, the box pages; Go MarginBox): text that
## would overflow the last line is cut at the last whole word that fits and ends with an ellipsis, never mid-word.
static func margin_box(text: String, limit: int, width: int, lines: int) -> String:
	if _fields(text).is_empty():
		return ""
	var ind := margin_indent(text)
	var out := _wrap(text, limit, ind, false, width)
	var ls := out.split("\n")
	if lines <= 0 or ls.size() <= lines:
		return out
	ls = ls.slice(0, lines)
	var last := ls[lines - 1].trim_prefix(ind)
	last = _shorten(last, func(v: String) -> bool: return byte_len(ind + v) <= width, true)
	ls[lines - 1] = ind + last
	return "\n".join(ls)


## Whether margin_box would show all of `text` in a box `width` columns wide and `lines` high (Go Fits).
static func fits(text: String, width: int, lines: int) -> bool:
	if _fields(text).is_empty():
		return true
	var out := _wrap(text, 1 << 20, margin_indent(text), false, width)
	if out.count("\n") >= lines or _squeeze(out) != _squeeze(text):
		return false
	for line in out.split("\n"):
		if byte_len(line) > width:
			return false   # a Latin word longer than the box, glued to Japanese text
	return true


## `s` without spaces, full-width spaces, line breaks and tabs (Go squeeze).
static func _squeeze(s: String) -> String:
	return s.replace(" ", "").replace("\u3000", "").replace("\n", "").replace("\r", "").replace("\t", "")


## `v` shortened from the end a whole word at a time (a glyph at a time for Japanese) with an ellipsis ("..." or the
## full-width "…" for Japanese) until `ok` accepts it (Go Elide): `v` itself when `ok` accepts it, "" when nothing does.
static func elide(v: String, ok: Callable) -> String:
	if ok.call(v):
		return v
	return _shorten(v, ok, false)


## Go shorten: elide without the unchanged `v`; `whole` first tries all of `v` with the ellipsis.
static func _shorten(v: String, ok: Callable, whole: bool) -> String:
	var ell := "\u2026" if _wide(v) else "..."
	if whole and ok.call(v + ell):
		return v + ell
	while not v.is_empty():
		var i := v.rfind(" ")
		if i > 0 and not _wide(v.substr(i)):
			v = v.substr(0, i)
		else:
			v = v.substr(0, v.length() - 1)
		while not v.is_empty() and " ,:;-\u3000\u3001".contains(v[v.length() - 1]):
			v = v.substr(0, v.length() - 1)
		if not v.is_empty() and ok.call(v + ell):
			return v + ell
	return ""


## `name` padded with leading spaces so it sits in the middle of the NAME_WIDTH label (Go CenterName): the BIOS draws
## it from the left border.
static func center_name(name: String) -> String:
	var n := byte_len(name)
	if n >= NAME_WIDTH - 1:
		return name
	return " ".repeat((NAME_WIDTH - n) / 2) + name


## Go `wrap`: breaks at `width` cells; `indent` starts every line, or with `keep_leading` each paragraph's own
## leading spaces are its indent.
static func _wrap(text: String, limit: int, indent: String, keep_leading: bool, width: int) -> String:
	var st := {"out": "", "line": "", "fresh": true, "indent": indent, "width": width}
	var paragraphs := text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
	for p in paragraphs.size():
		var paragraph := paragraphs[p]
		if p > 0:
			if byte_len(st["out"]) + 1 > limit:
				break
			st["out"] = str(st["out"]) + "\n"
		if keep_leading:
			var n := 0
			while n < paragraph.length() and (paragraph[n] == " " or paragraph[n] == "\u3000"):
				n += 1
			st["indent"] = paragraph.substr(0, n)
		var start := str(st["indent"])
		if _fields(paragraph).is_empty():
			start = ""
		if byte_len(str(st["out"]) + start) > limit:
			break
		st["out"] = str(st["out"]) + start
		st["line"] = start
		st["fresh"] = true
		for word: String in _fields(paragraph):
			var token := ""
			var space := true
			for i in word.length():
				var ch := word[i]
				if byte_len(ch) > 1:
					if not token.is_empty():
						if not _add(st, token, space, limit):
							return st["out"]
						token = ""
						space = false
					if not _add(st, ch, space, limit):
						return st["out"]
					space = false
				else:
					token += ch
			if not token.is_empty():
				if byte_len(token) > width or not _add(st, token, space, limit):
					return st["out"]
	return st["out"]


## Go's `add` closure: puts `token` on the current line (after a space when `space`) or on a new indented one.
static func _add(st: Dictionary, token: String, space: bool, limit: int) -> bool:
	var line := str(st["line"])
	var sep := ""
	if not bool(st["fresh"]):
		if byte_len(line) + byte_len(token) + (1 if space else 0) > int(st["width"]):
			sep = "\n" + str(st["indent"])
		elif space:
			sep = " "
	var out := str(st["out"])
	if byte_len(out + sep + token) > limit:
		return false
	st["out"] = out + sep + token
	st["line"] = str(st["indent"]) + token if sep.begins_with("\n") else line + sep + token
	st["fresh"] = false
	return true


## Go `strings.Fields`: the runs of non-space characters (Unicode white space, as Go's unicode.IsSpace).
static func _fields(s: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c in [0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0x85, 0xA0, 0x1680, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000] \
				or (c >= 0x2000 and c <= 0x200A):
			if not cur.is_empty():
				out.append(cur)
				cur = ""
		else:
			cur += s[i]
	if not cur.is_empty():
		out.append(cur)
	return out
