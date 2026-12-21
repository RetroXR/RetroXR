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
## A dialogue line of the BS-X text box, in bytes.
const LINE_WIDTH := 32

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
## kept, and the whole at most `limit` bytes. A Latin word wider than a line ends the text there, as in Go.
static func dialogue(text: String, limit: int) -> String:
	var st := {"out": "", "line": ""}
	var paragraphs := text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
	for p in paragraphs.size():
		if p > 0:
			if byte_len(st["out"]) + 1 > limit:
				break
			st["out"] = str(st["out"]) + "\n"
			st["line"] = ""
		for word: String in _fields(paragraphs[p]):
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
				if byte_len(token) > LINE_WIDTH or not _add(st, token, space, limit):
					return st["out"]
	return st["out"]


## Go's `add` closure: puts `token` on the current line (after a space when `space`) or on a new one.
static func _add(st: Dictionary, token: String, space: bool, limit: int) -> bool:
	var line := str(st["line"])
	var sep := ""
	if not line.is_empty():
		if byte_len(line) + byte_len(token) + 1 > LINE_WIDTH:
			sep = "\n"
		elif space:
			sep = " "
	var out := str(st["out"])
	if byte_len(out + sep + token) > limit:
		return false
	st["out"] = out + sep + token
	st["line"] = token if sep == "\n" else line + sep + token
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
