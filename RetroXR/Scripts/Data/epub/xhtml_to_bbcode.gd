extends RefCounted
## Converts one EPUB chapter's XHTML body into the BBCode subset src/ui/reader.tscn's
## RichTextLabel renders (PM decision 5, docs/MEDIA_SYSTEM_DESIGN.md section 8/M5 package
## F). Pure - no file/network access, no Godot node, safe to unit-test directly.
##
## Deliberately NOT built on XMLParser: real-world EPUB XHTML frequently carries entities
## (`&nbsp;` chief among them) that are only legal under an XHTML DTD a strict XML parser
## won't fetch, and one malformed/unclosed tag anywhere in a chapter would otherwise blank
## the whole page. A small hand-rolled tag/text tokenizer degrades gracefully instead:
## unknown or slightly-off markup just falls through as stripped tags around kept text.
##
## Handling summary:
##   h1-h6      -> [font_size=N]...[/font_size], N a step up from the body size the
##                 page is set in (convert()'s body_px), one blank line after
##   p, br      -> paragraph breaks / line breaks
##   b, strong  -> [b]...[/b]        i, em -> [i]...[/i]        u -> [u]...[/u]
##   blockquote -> [indent]...[/indent]
##   ul, li     -> "• " bullets, nested lists indented one level further
##   ol, li     -> "N. " numbered bullets, nested lists indented one level further
##   img, image -> stripped, replaced with a "[image omitted]" placeholder line (an SVG
##                 <image>, as a Calibre title page shows its picture, is one too)
##   a          -> tag stripped, link text kept
##   style="color:#rgb/#rrggbb" on any element -> [color=#..]...[/color] round its content (other CSS is ignored)
##   div, section, article, header, footer, figure, tr, ... (LINE_TAGS) -> a line of
##                 their own; a <p> opened after running text starts a paragraph
##   head/script/style/title -> element and its whole text content dropped
##   anything else -> tag stripped, inner text kept
## Entities: numeric (decimal/hex) and the named ones of HTML's Latin-1 set plus its
## common punctuation (&rsquo; &mdash; &hellip; ...), in one pass; an unknown name is
## left as written. &nbsp; is a plain space.
## Runs of whitespace collapse to a single space; the tag/text tokenizer, not layout, owns
## line breaks, so authors' source indentation never leaks into the rendered page.

## Each heading's size over the body text's. They were fixed pixels (28 for an h1)
## while the page sets its body at 43 px, so every heading came out smaller than
## the text under it.
const HEADING_SCALES := {
	"h1": 1.6, "h2": 1.4, "h3": 1.25, "h4": 1.12, "h5": 1.05, "h6": 1.0,
}
## The body size TextPageRenderer sets by default (1536 px page x 0.028).
const DEFAULT_BODY_PX := 43

## Elements whose entire content (tags and text alike) is dropped.
const SKIP_CONTENT_TAGS := ["head", "script", "style", "title"]

## Elements with no meaningful content of their own - stripped without a placeholder.
const TRANSPARENT_TAGS := [
	"a", "span", "html", "body", "small", "sup", "sub", "abbr", "cite", "code",
	"thead", "tbody", "td", "th",
]

## Block elements with no markup of their own: each starts and ends on a line of
## its own. They were transparent, so text sitting straight in a <div> ran into
## the next block (Project Gutenberg's header: "...using this eBook. Title: ...").
const LINE_TAGS := [
	"div", "section", "article", "header", "footer", "nav", "figure", "figcaption",
	"pre", "hr", "table", "tr", "aside", "address", "main", "dl", "dt", "dd",
]

const TAG_RE := "<(/?)\\s*([a-zA-Z][a-zA-Z0-9]*)([^>]*?)(/?)\\s*>"
const ENTITY_RE := "&(#[xX][0-9a-fA-F]+|#[0-9]+|[A-Za-z][A-Za-z0-9]*);"
## Named entities this decodes, to their code points. Generated from Python's
## html.entities: Latin-1 (160-255) and the punctuation books use.
const NAMED_ENTITIES := {
	"amp": 38, "lt": 60, "gt": 62, "quot": 34, "apos": 39,
	"nbsp": 160, "iexcl": 161, "cent": 162, "pound": 163, "curren": 164, "yen": 165,
	"brvbar": 166, "sect": 167, "uml": 168, "copy": 169, "ordf": 170, "laquo": 171, "not": 172,
	"shy": 173, "reg": 174, "macr": 175, "deg": 176, "plusmn": 177, "sup2": 178, "sup3": 179,
	"acute": 180, "micro": 181, "para": 182, "middot": 183, "cedil": 184, "sup1": 185,
	"ordm": 186, "raquo": 187, "frac14": 188, "frac12": 189, "frac34": 190, "iquest": 191,
	"Agrave": 192, "Aacute": 193, "Acirc": 194, "Atilde": 195, "Auml": 196, "Aring": 197,
	"AElig": 198, "Ccedil": 199, "Egrave": 200, "Eacute": 201, "Ecirc": 202, "Euml": 203,
	"Igrave": 204, "Iacute": 205, "Icirc": 206, "Iuml": 207, "ETH": 208, "Ntilde": 209,
	"Ograve": 210, "Oacute": 211, "Ocirc": 212, "Otilde": 213, "Ouml": 214, "times": 215,
	"Oslash": 216, "Ugrave": 217, "Uacute": 218, "Ucirc": 219, "Uuml": 220, "Yacute": 221,
	"THORN": 222, "szlig": 223, "agrave": 224, "aacute": 225, "acirc": 226, "atilde": 227,
	"auml": 228, "aring": 229, "aelig": 230, "ccedil": 231, "egrave": 232, "eacute": 233,
	"ecirc": 234, "euml": 235, "igrave": 236, "iacute": 237, "icirc": 238, "iuml": 239,
	"eth": 240, "ntilde": 241, "ograve": 242, "oacute": 243, "ocirc": 244, "otilde": 245,
	"ouml": 246, "divide": 247, "oslash": 248, "ugrave": 249, "uacute": 250, "ucirc": 251,
	"uuml": 252, "yacute": 253, "thorn": 254, "yuml": 255, "OElig": 338, "oelig": 339,
	"Scaron": 352, "scaron": 353, "Yuml": 376, "fnof": 402, "circ": 710, "tilde": 732,
	"ensp": 8194, "emsp": 8195, "thinsp": 8201, "zwnj": 8204, "zwj": 8205, "lrm": 8206,
	"rlm": 8207, "ndash": 8211, "mdash": 8212, "lsquo": 8216, "rsquo": 8217, "sbquo": 8218,
	"ldquo": 8220, "rdquo": 8221, "bdquo": 8222, "dagger": 8224, "Dagger": 8225, "bull": 8226,
	"hellip": 8230, "permil": 8240, "prime": 8242, "Prime": 8243, "lsaquo": 8249, "rsaquo": 8250,
	"oline": 8254, "frasl": 8260, "euro": 8364, "trade": 8482, "larr": 8592, "uarr": 8593,
	"rarr": 8594, "darr": 8595, "harr": 8596, "minus": 8722, "le": 8804, "ge": 8805, "ne": 8800,
	"infin": 8734, "asymp": 8776, "hearts": 9829, "spades": 9824, "clubs": 9827, "diams": 9830,
	"loz": 9674, "alpha": 945, "beta": 946, "gamma": 947, "delta": 948, "pi": 960, "mu": 956,
	"sigma": 963, "omega": 969, "lambda": 955, "theta": 952,
}
const WHITESPACE_RE := "[ \\t\\r\\n]+"
## XML prolog, DOCTYPE and comments: not tags (TAG_RE needs a letter first), so without
## this they would leak into the text as "<?xml version=..." on a book's first page.
const PROLOG_RE := "<\\?[\\s\\S]*?\\?>|<!DOCTYPE[^>]*>|<!--[\\s\\S]*?-->"

static var _tag_regex: RegEx = null
static var _entity_regex: RegEx = null
static var _whitespace_regex: RegEx = null
static var _prolog_regex: RegEx = null


static func _ensure_regexes() -> void:
	if _tag_regex != null:
		return
	_tag_regex = RegEx.new()
	_tag_regex.compile(TAG_RE)
	_entity_regex = RegEx.new()
	_entity_regex.compile(ENTITY_RE)
	_whitespace_regex = RegEx.new()
	_whitespace_regex.compile(WHITESPACE_RE)
	_prolog_regex = RegEx.new()
	_prolog_regex.compile(PROLOG_RE)


## Converts one XHTML document/fragment's markup into BBCode text. `body_px` is the
## size the page sets its body text in, which the headings are sized from.
static func convert(raw_xhtml: String, body_px: int = DEFAULT_BODY_PX) -> String:
	_ensure_regexes()
	var xhtml: String = _prolog_regex.sub(raw_xhtml, "", true)

	var out := ""
	var pos := 0
	var length := xhtml.length()

	var list_stack: Array = []      # each entry: {"type": "ul"/"ol", "count": int}
	var skip_depth := 0             # >0 while inside a SKIP_CONTENT_TAGS element
	var color_stack: Array[String] = []   # the tags that opened a [color], innermost last

	while pos < length:
		var m: RegExMatch = _tag_regex.search(xhtml, pos)
		if m == null:
			out = _append_text(out, _emit_text(xhtml.substr(pos), skip_depth))
			break

		if m.get_start() > pos:
			out = _append_text(out, _emit_text(xhtml.substr(pos, m.get_start() - pos), skip_depth))

		var closing: bool = m.get_string(1) == "/"
		var tag: String = m.get_string(2).to_lower()
		var self_closing: bool = m.get_string(4) == "/"
		pos = m.get_end()

		if skip_depth > 0:
			if tag in SKIP_CONTENT_TAGS:
				if closing:
					skip_depth -= 1
				elif not self_closing:
					skip_depth += 1
			continue

		if tag in SKIP_CONTENT_TAGS:
			if not closing and not self_closing:
				skip_depth += 1
			continue

		# A colour closes inside its element's own closing markup ([font_size][color]..[/color][/font_size]).
		if closing and not color_stack.is_empty() and color_stack[color_stack.size() - 1] == tag:
			color_stack.pop_back()
			out += "[/color]"
		# <body>'s colour is the page's ink (EpubPackage.page_colors), not a run of text.
		var color := style_color(m.get_string(3)) if not closing and not self_closing and tag != "body" else ""

		if HEADING_SCALES.has(tag):
			if closing:
				out += "[/font_size]\n\n"
			else:
				out += "[font_size=%d]" % maxi(roundi(body_px * float(HEADING_SCALES[tag])), 8)
				if self_closing:
					out += "[/font_size]\n\n"
			if not color.is_empty():
				out += "[color=%s]" % color
				color_stack.append(tag)
			continue

		match tag:
			"p":
				if closing or self_closing:
					out += "\n\n"
				else:
					# Opened after running text (a <div>'s own words): a new paragraph.
					out = _paragraph_break(out)
			"br":
				out += "\n"
			"b", "strong":
				out += "[/b]" if closing else "[b]"
			"i", "em":
				out += "[/i]" if closing else "[i]"
			"u":
				out += "[/u]" if closing else "[u]"
			"blockquote":
				if closing:
					out += "[/indent]\n\n"
				else:
					out += "[indent]"
			"ul", "ol":
				if closing:
					if not list_stack.is_empty():
						list_stack.pop_back()
					out += "\n"
				else:
					if not list_stack.is_empty():
						out += "\n"
					list_stack.append({"type": tag, "count": 0})
					if self_closing:
						list_stack.pop_back()
			"li":
				if not closing:
					out += _list_bullet(list_stack)
					if self_closing:
						out += "\n"
				else:
					out += "\n"
			"img", "image":
				if not closing:
					out += "[image omitted]\n"
			_:
				if tag in LINE_TAGS:
					out = _line_break(out)
				# anything else (TRANSPARENT_TAGS, unknown tags) is stripped
		if not color.is_empty():
			out += "[color=%s]" % color
			color_stack.append(tag)

	# A colour left open by a malformed chapter is closed, so it does not run into the next page's markup.
	for _c in color_stack:
		out += "[/color]"
	return _finalize(out)


## The `color` an element's attributes set inline ("#rrggbb", lower case), or "": `style="color: #ffdf53"` and the
## three-digit form. Only hex: a named or rgb() colour is left to the page's ink.
static func style_color(attrs: String) -> String:
	return str(_style_props(attrs).get("color", ""))


## A document's <body> style, the hex colours only: {"background-color": "#..", "color": "#.."} (keys absent when
## unset). Read by EpubPackage.page_colors for the page's paper and ink.
static func body_style(raw_xhtml: String) -> Dictionary:
	var re := RegEx.create_from_string("(?is)<body\\b([^>]*)>")
	var m := re.search(raw_xhtml)
	if m == null:
		return {}
	var props := _style_props(m.get_string(1))
	var out := {}
	for k: String in ["background-color", "color"]:
		if props.has(k):
			out[k] = props[k]
	return out


static func _style_props(attrs: String) -> Dictionary:
	var re := RegEx.create_from_string("(?i)style\\s*=\\s*[\"']([^\"']*)[\"']")
	var m := re.search(attrs)
	var out := {}
	if m == null:
		return out
	var hex := RegEx.create_from_string("^#([0-9a-f]{3}|[0-9a-f]{6})$")
	for decl: String in m.get_string(1).split(";", false):
		var kv := decl.split(":", false, 1)
		if kv.size() != 2:
			continue
		var value := kv[1].strip_edges().to_lower()
		if hex.search(value) == null:
			continue
		if value.length() == 4:
			value = "#" + value[1] + value[1] + value[2] + value[2] + value[3] + value[3]
		out[kv[0].strip_edges().to_lower()] = value
	return out


## One list-item bullet ("• " or "N. "), indented by nesting depth, and bumps the
## innermost list's counter when it is an ordered list.
static func _list_bullet(list_stack: Array) -> String:
	if list_stack.is_empty():
		return "• "
	var depth: int = list_stack.size() - 1
	var indent: String = "    ".repeat(depth)
	var top: Dictionary = list_stack[list_stack.size() - 1]
	if top["type"] == "ol":
		top["count"] += 1
		return "%s%d. " % [indent, int(top["count"])]
	return "%s• " % indent


## Decodes entities and collapses whitespace in one text run; "" while inside a
## SKIP_CONTENT_TAGS element (its text never reaches the output). A run that is only
## whitespace is one space, as a browser makes it: an "</em>" and a "<strong>"
## on the next source line are two words. Where that space would start a line, _append_text drops it, so the
## indentation between block tags still never reaches the page.
static func _emit_text(raw: String, skip_depth: int) -> String:
	if skip_depth > 0 or raw == "":
		return ""
	if raw.strip_edges() == "":
		return " "
	var decoded := _decode_entities(raw).replace("[", "[lb]")
	return _whitespace_regex.sub(decoded, " ", true)


## `out` ending a line: a newline unless it already ends one (or nothing is written).
static func _line_break(out: String) -> String:
	var trimmed := out.rstrip(" ")
	if trimmed.is_empty() or trimmed.ends_with("\n"):
		return trimmed
	return trimmed + "\n"


## `out` ending a paragraph: a blank line after it unless there is one already.
static func _paragraph_break(out: String) -> String:
	var trimmed := out.rstrip(" ")
	if trimmed.is_empty() or trimmed.ends_with("\n\n"):
		return trimmed
	return trimmed + ("\n" if trimmed.ends_with("\n") else "\n\n")


## `out` with `text` after it, less a leading space where the line is still empty
## or already ends in one.
static func _append_text(out: String, text: String) -> String:
	if text.begins_with(" ") and (out.is_empty() or out.ends_with("\n") or out.ends_with(" ")):
		text = text.lstrip(" ")
	return out + text


## Numeric and named entities, in ONE pass so a decoded "&" never starts another
## ("&amp;lt;" reads "&lt;", not "<"). A name not in NAMED_ENTITIES stays as written.
static func _decode_entities(text: String) -> String:
	if not text.contains("&"):
		return text
	var result := ""
	var at := 0
	for m: RegExMatch in _entity_regex.search_all(text):
		result += text.substr(at, m.get_start() - at)
		at = m.get_end()
		var body: String = m.get_string(1)
		var code_point := -1
		if body.begins_with("#x") or body.begins_with("#X"):
			code_point = ("0x" + body.substr(2)).hex_to_int()
		elif body.begins_with("#"):
			code_point = body.substr(1).to_int()
		elif body == "nbsp":
			code_point = 32
		elif NAMED_ENTITIES.has(body):
			code_point = int(NAMED_ENTITIES[body])
		if code_point > 0:
			result += char(code_point)
		elif code_point < 0:
			result += m.get_string()
	return result + text.substr(at)


## Trims stray leading/trailing whitespace left by block-tag spacing and collapses three
## or more consecutive newlines (nested block closes stacking up) down to one blank line.
static func _finalize(text: String) -> String:
	var lines: PackedStringArray = text.split("\n")
	for i in lines.size():
		lines[i] = lines[i].strip_edges(false, true)  # trailing spaces only, keep leading indent
	var joined: String = "\n".join(lines)
	while joined.find("\n\n\n") != -1:
		joined = joined.replace("\n\n\n", "\n\n")
	return joined.strip_edges()
