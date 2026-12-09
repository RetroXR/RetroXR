## VCRTape — pickable VHS-style cassette carrying a video file path.
## Must be in the "vcr_tape" group to snap into a VCRPlayer's TapeSlot.
class_name VCRTape
extends XRToolsPickable


## The full path to the video file this tape represents
## — or a playlist (.m3u/.m3u8) of several, played one after another.
@export_global_file("*.mp4", "*.mkv", "*.avi", "*.webm", "*.mov", "*.m3u", "*.m3u8") var video_path: String = "":
	set(v):
		video_path = v
		# How long it is decides which cassette it is on, and is read as it is
		# given its recording: before the tape is in the room, so a shell drawn
		# as it appears is drawn at its size.
		if recording_seconds <= 0.0:
			note_recording_seconds(recording_length(v))
		if is_node_ready():
			_request_label_art()

## Display label (video name, shown on the tape face and in spawn menu)
@export var video_label: String = "":
	set(v):
		video_label = v
		_update_label()
		# RetroXR's own labels print the name: a renamed tape draws them again.
		if is_node_ready():
			_paint_missing()


## Which recording the tape stands in, counted from 0, for a tape that is a
## playlist of several (RomLibrary.video_recordings). Always 0 for one file.
var tape_track: int = 0
## Where the tape stands, in seconds from the start of that recording. A tape
## keeps its place. The deck it is in writes this as it plays, winds and stops
## (VCRPlayer._note_tape) and reads it when the tape goes in, so one taken out
## half way through and put back, into this deck or another, carries on from
## where it was. A save keeps it too. The audio cassette has the same.
var tape_time: float = 0.0
## How far through the recording the tape is, 0 to 1, for anything that shows
## the tape itself (VhsCassette's reels).
var tape_progress: float = 0.0
## How the tape is moving right now: 0 still (out of a deck, stopped or paused),
## 1 playing, more winding on, less than 0 winding back.
var tape_speed: float = 0.0

## The cassettes a recording is put on, by their NTSC names: T-5 runs five
## minutes. A recording goes on the shortest that holds it, and plays out into
## blank tape to that cassette's end, as a short clip dubbed onto a real tape
## does: it has to be rewound before it plays again. One longer than the
## longest is spread over that.
const CASSETTES: Array[int] = [5, 10, 15, 20, 30, 60, 90, 120, 160, 180, 210]
## How long the tape's recordings are, in seconds, all of them for a playlist; 0
## until known. Read from the file's own header as the tape is given it (an MP4
## or QuickTime movie header, a WAV header), or measured by the first deck to
## play it. Saved.
var recording_seconds: float = 0.0
## Which cassette it is, T-<this>, in minutes; 0 until the recording's length is
## known. Chosen once and kept: a cassette does not change size. Saved.
var cassette: int = 0:
	set(v):
		if v == cassette:
			return
		cassette = v
		# RetroXR's own labels name the cassette: one first measured by a deck draws them again.
		if is_node_ready():
			_paint_missing()
## Seconds into the blank tape after the last recording; 0 while the tape stands
## in its recordings. Written by the deck playing or winding it. Saved.
var tape_blank: float = 0.0

## Where the label picture sits: 0.5 mm over the cassette's face label (VhsCassette's LabelFace, 80 x 48 mm in
## the standard's top recess, its surface 12.26 mm up and its center 4 mm toward the spine) and under the text.
const _ART_Z := 0.0128
const _ART_CENTER := Vector2(0.0, -0.004)
## The paper it is printed on, which the picture is fitted inside.
const _ART_BOX := Vector2(0.078, 0.046)
## The spine label (LabelSpine, 150 x 21 mm on the -Y edge, the one a deck shows): the picture lies 0.4 mm off it.
const _SPINE_AT := Vector3(0.010, -0.0522, -0.0005)
const _SPINE_BOX := Vector2(0.148, 0.019)

## Finds and decodes the pictures beside the video file (MediaLabelArt): the
## sticker for the face (LabelArt) and a strip for the spine (SpineArt). A slot
## with no picture wears RetroXR's own label (MediaLabelPainter), naming the
## video and its cassette. Derived from video_path, never saved.
var _labels: MediaLabelLoader = null
var _download_status := ""
## The video's own pictures, RetroXR's labels for the slots with none, and which slots those are.
var _pic_front: Texture2D = null
var _pic_spine: Texture2D = null
var _gen_front: Texture2D = null
var _gen_spine: Texture2D = null
var _missing_front := false
var _missing_spine := false
## Bumped by every paint: a paint that finishes after a newer one has started is dropped.
var _paint_token := 0


## The drawn cassette (VhsCassette), wound to where this tape stands.
@onready var _cassette: VhsCassette = get_node_or_null("Cassette") as VhsCassette
## What the cassette was last wound to, so it is wound again only when the tape moved.
var _wound_at := Vector2(-1.0, -1.0)

## A mod that draws the whole tape itself dresses VCRTape under this key and hangs a node named Shell on it (the
## xenu.vhs mod did until 0.2.0, which only swaps VhsCassette's model). The game's cassette then steps aside, as the
## audio cassette's does, so a tape is never drawn twice.
const DRESS_CLASS := &"VCRTape"
const DRESS_KEY := "shell"
## The spine label such a mod adds beside the game's SpineTitle.
const MOD_SPINE := "SpineLabel"
static var _logged_dresser := "-"


func _ready() -> void:
	super()   # XRToolsPickable._ready collects grab points (SnapGrabPoint)
	_step_aside_for_a_shell()
	_labels = MediaLabelLoader.new()
	_labels.name = "LabelLoader"
	_labels.art_ready.connect(_on_label_art)
	add_child(_labels)
	_update_label()
	_request_label_art()


## A mod's hook runs as the tape enters the tree, before this: a Shell on it, or a mod holding the claim, means the
## mod draws this tape, and the game's cassette goes (it would draw a second one through the mod's).
func _step_aside_for_a_shell() -> void:
	var dresser := "a shell already on it" if has_node("Shell") else ""
	if dresser.is_empty():
		var mods := get_node_or_null("/root/Mods")
		if mods != null and mods.has_method("dresser_of"):
			dresser = str(mods.call("dresser_of", DRESS_CLASS, DRESS_KEY))
	if dresser.is_empty() or _cassette == null:
		return
	if dresser != _logged_dresser:
		_logged_dresser = dresser
		print("[VHS] video tapes dressed by %s: the game's cassette steps aside" % dresser)
	remove_child(_cassette)
	_cassette.queue_free()
	_cassette = null
	var spine := get_node_or_null("SpineTitle") as Label3D
	if spine != null and has_node(MOD_SPINE):
		spine.visible = false


func _update_label() -> void:
	var lbl := get_node_or_null("VideoLabel") as Label3D
	if lbl:
		lbl.text = video_label
	var spine := get_node_or_null("SpineTitle") as Label3D
	if spine:
		spine.text = video_label


## Wind the drawn cassette to where the tape stands: its packs, reels and the runs of tape between them follow
## the deck's writes to tape_progress / tape_blank, on the cassette this recording went onto (T-n).
func _process(_delta: float) -> void:
	if _cassette == null:
		return
	var minutes := float(cassette) if cassette > 0 else 120.0
	var along := tape_seconds() / cassette_seconds() if cassette > 0 and recording_seconds > 0.0 \
		else clampf(tape_progress, 0.0, 1.0)
	var now := Vector2(minutes, along)
	if now.is_equal_approx(_wound_at):
		return
	_wound_at = now
	_cassette.tape_minutes = minutes
	_cassette.progress = along


## The cassette's own flap, 0 shut .. 1 open: a deck's mechanism opens it as it lowers the tape onto its reels.
func set_flap(open: float) -> void:
	if _cassette != null:
		_cassette.door_open = open


## Look for the pictures beside the video; they decode off the main thread. A
## slot with none wears RetroXR's label (the loader says nothing for a path
## that stays "", so "none" is taken from the path itself).
func _request_label_art() -> void:
	var front := MediaLabelArt.sidecar(video_path)
	var spine := MediaLabelArt.sidecar(video_path, " spine")
	_labels.request({&"front": front, &"spine": spine})
	_missing_front = front.is_empty()
	_missing_spine = spine.is_empty()
	if _missing_front:
		_pic_front = null
	if _missing_spine:
		_pic_spine = null
	_paint_missing()


## A picture landed for a slot, or a slot lost its picture (a null `tex`): that
## one then wears RetroXR's label.
func _on_label_art(slot: StringName, tex: Texture2D) -> void:
	if slot == &"front":
		_pic_front = tex
		_missing_front = tex == null
	else:
		_pic_spine = tex
		_missing_spine = tex == null
	if tex == null:
		_paint_missing()
	_lay_art()


## The name RetroXR's labels print: the tape's title, else the video's file name.
func _label_title() -> String:
	return video_label if not video_label.is_empty() else video_path.get_file().get_basename()


## Draw RetroXR's label for each slot with no picture, then lay them on. Until a
## deck or the file's header says which cassette it is, it is the T-120 the
## drawn reels show. Nothing to name it by: none, and the title text shows.
func _paint_missing() -> void:
	if _labels == null:
		return
	_paint_token += 1
	var token := _paint_token
	var title := _label_title()
	if title.is_empty() or not (_missing_front or _missing_spine):
		_gen_front = null
		_gen_spine = null
		_lay_art()
		return
	var tape := "T-%d" % (cassette if cassette > 0 else 120)
	var front: Texture2D = null
	var spine: Texture2D = null
	if _missing_front:
		front = await MediaLabelPainter.vhs_face(self, title, tape)
	if _missing_spine and is_instance_valid(self):
		spine = await MediaLabelPainter.vhs_spine(self, title, tape)
	if not is_instance_valid(self) or token != _paint_token:
		return
	_gen_front = front
	_gen_spine = spine
	_lay_art()


## The video's picture in each slot, else RetroXR's label for it; but a mod that
## hangs a spine label of its own keeps its spine (a picture still goes on, as before).
func _lay_art() -> void:
	var front := _pic_front if _pic_front != null else (_gen_front if _missing_front else null)
	var spine_tex := _pic_spine if _pic_spine != null else \
		(_gen_spine if _missing_spine and not has_node(MOD_SPINE) else null)
	MediaLabelArt.show_quad(self, "LabelArt", front, _ART_BOX,
		Transform3D(Basis.IDENTITY, Vector3(_ART_CENTER.x, _ART_CENTER.y, _ART_Z)))
	_apply_label_text_visibility()
	# A quad faces +Z; turned +90 degrees about X it faces -Y, out of the spine, with
	# the top of the picture toward the cassette's top, which reads right from behind.
	MediaLabelArt.show_quad(self, "SpineArt", spine_tex, _SPINE_BOX,
		Transform3D(Basis(Vector3.RIGHT, PI / 2.0), _SPINE_AT))
	var spine := get_node_or_null("SpineTitle") as Label3D
	if spine:
		spine.visible = spine_tex == null and not has_node(MOD_SPINE)


## The picture carries the title itself, so the text steps aside for it: except
## while a transfer reports progress, which only the text can show.
func _apply_label_text_visibility() -> void:
	var lbl := get_node_or_null("VideoLabel") as Label3D
	if lbl:
		lbl.visible = get_node_or_null("LabelArt") == null or not _download_status.is_empty()


## Returns the video path — called by VCRPlayer when the tape snaps in
func get_video_path() -> String:
	return video_path


## Netplay: show transfer progress on the tape label (empty string restores the
## video label). Called by NetObjectSync while fetching a tape's recordings.
func net_set_download_status(status: String) -> void:
	_download_status = status
	var lbl := get_node_or_null("VideoLabel") as Label3D
	if lbl:
		lbl.text = video_label if status.is_empty() else status
	_apply_label_text_visibility()


## What the generic object menu lists under its title (ObjectOptionsPanel):
## where the tape stands, on the deck's own counter (and in which recording, for
## a playlist), and the file it carries. The share of the tape is left off until
## a deck has measured its length.
func options_info() -> Array:
	var at := VCRClock.counter(tape_time)
	if RomLibrary.is_playlist(video_path):
		at = "Recording %d, %s" % [tape_track + 1, at]
	if tape_blank > 0.0:
		at = "Blank tape, %s past the recording" % VCRClock.counter(tape_blank)
	elif tape_progress > 0.0:
		at += "  (%d%%)" % roundi(tape_progress * 100.0)
	if at_tape_end():
		at += ", at the end"
	var size := "T-%d" % cassette if cassette > 0 else "Not known until played"
	return [["Cassette", size], ["Position", at],
		["Path", video_path if video_path != "" else "None"]]


# --- The cassette ---

## The cassette a recording `seconds` long goes on, in minutes: the shortest
## that holds it, or the longest.
static func cassette_for(seconds: float) -> int:
	for minutes: int in CASSETTES:
		if minutes * 60.0 >= seconds:
			return minutes
	return CASSETTES[-1]


## Take the recordings' length, once it is known; the first length known also
## chooses the cassette.
func note_recording_seconds(seconds: float) -> void:
	if seconds <= 0.0:
		return
	recording_seconds = seconds
	if cassette <= 0:
		cassette = cassette_for(seconds)


## How long the whole cassette plays, in seconds; 0 while it is not known.
func cassette_seconds() -> float:
	return cassette * 60.0


## How much blank tape follows the recordings, in seconds.
func blank_seconds() -> float:
	if cassette <= 0 or recording_seconds <= 0.0:
		return 0.0
	return maxf(cassette_seconds() - recording_seconds, 0.0)


## Where the tape stands along the whole cassette, in seconds from its start;
## how far through its recordings it is, then the blank tape after them. A
## recording longer than the cassette is spread over it.
func tape_seconds() -> float:
	var into := clampf(tape_progress, 0.0, 1.0) * minf(recording_seconds, cassette_seconds())
	return minf(into + tape_blank, cassette_seconds())


## True when the tape has been played or wound to the very end of the cassette,
## and has to be rewound before it plays again.
func at_tape_end() -> bool:
	return tape_progress >= 1.0 and tape_blank >= blank_seconds()


## How long a tape's recordings are, in seconds, all of a playlist's added up,
## from the files' own headers; 0 when one of them cannot be read that way (a
## deck measures it when it plays it).
static func recording_length(path: String) -> float:
	if path.is_empty():
		return 0.0
	var total := 0.0
	for file: String in RomLibrary.video_recordings(path):
		var seconds := file_length(file)
		if seconds <= 0.0:
			return 0.0
		total += seconds
	return total


## One file's length in seconds from its header, or 0.
static func file_length(path: String) -> float:
	# A film on a media server: its manifest said how long it runs (RemoteMedia).
	if RemoteMedia.is_remote(path):
		return maxf(RemoteMedia.length_of(path), 0.0)
	match path.get_extension().to_lower():
		"mp4", "m4v", "mov":
			return _movie_length(path)
		"wav":
			return _wave_length(path)
	return 0.0


## An MP4 or QuickTime file's length: the movie header (mvhd) in its movie box
## (moov), its duration over its timescale. The boxes are walked by their sizes,
## so a file with its movie box after its picture costs a few seeks, not a read.
static func _movie_length(path: String) -> float:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0.0
	f.big_endian = true
	var end := f.get_length()
	var at := 0
	var inside := -1
	while at + 8 <= end:
		f.seek(at)
		var size := int(f.get_32())
		var kind := f.get_buffer(4).get_string_from_ascii()
		var head := 8
		if size == 1:
			size = int(f.get_64())
			head = 16
		elif size == 0:
			size = end - at
		if size < head:
			break
		if kind == "moov" and inside < 0:
			# Into the movie box: its children follow its own header.
			inside = at + size
			at += head
			continue
		if kind == "mvhd" and inside > 0:
			var version := f.get_8()
			f.get_buffer(3)
			var timescale := 0
			var duration := 0
			if version == 1:
				f.get_buffer(16)
				timescale = int(f.get_32())
				duration = int(f.get_64())
			else:
				f.get_buffer(8)
				timescale = int(f.get_32())
				duration = int(f.get_32())
			return float(duration) / float(timescale) if timescale > 0 and duration > 0 else 0.0
		at += size
		if inside > 0 and at >= inside:
			break
	return 0.0


## A WAV file's length: its data over the bytes a second its format plays.
static func _wave_length(path: String) -> float:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 12 or f.get_buffer(4).get_string_from_ascii() != "RIFF":
		return 0.0
	f.get_32()
	if f.get_buffer(4).get_string_from_ascii() != "WAVE":
		return 0.0
	var per_second := 0
	while f.get_position() + 8 <= f.get_length():
		var kind := f.get_buffer(4).get_string_from_ascii()
		var size := int(f.get_32())
		var next := f.get_position() + size + (size & 1)
		if kind == "fmt ":
			f.get_buffer(8)
			per_second = int(f.get_32())
		elif kind == "data":
			return float(size) / float(per_second) if per_second > 0 else 0.0
		f.seek(next)
	return 0.0
