## SystemAvPorts — a console's phono sockets and where what goes in them ends up.
##
## Lifted out of system.gd (its "Cable management" A/V half). Hardware with real
## A/V sockets (the NES, the Wii's multi-out) wears them instead of a captive
## lead, and nothing plays until a lead is run to a set. This builds the sockets,
## and every time a plug is seated or pulled anywhere on a lead it is asked again
## where the picture and the sound now go (AvSource.resolve) and tells the sets.
##
## The state stays readable on the machine under its old names (_av_ports, _av_tv,
## _av_stereo, _av_speaker_l/_r): tests, probes and the mods' probes read and
## stand those in, so RetroSystem forwards them here as properties.
class_name SystemAvPorts
extends Node

var _host: RetroSystem = null
var _audio: SystemAudio = null

## The sockets built, in channel order. Empty on a machine with a captive lead.
var ports: Array = []
## The sink carrying this console's SOUND. Node3D, not RetroTV: a pair of powered
## speakers is a sink with no screen, and the picture can be going somewhere else
## entirely.
var audio_sink: Node3D = null
## The set showing the PICTURE: the first video sink.
var video_tv: RetroTV = null
## Every sink this machine currently reaches — each has been told it is here, and
## each decides for itself which of its inputs that means.
var sinks: Array[Node3D] = []
## True once an AUDIO_R socket exists — stereo hardware. Mono hardware has one
## audio socket, and its single cord drives BOTH voices to the same speaker.
var stereo: bool = false
## Which of the set's speakers each audio channel reaches — 0 left, 1 right, -1
## nowhere. The picture, the sound and the set's controls each follow a different
## cord, because a lead can carry any of them alone.
var speaker_l: int = -1
var speaker_r: int = -1
## Each cord as "OUT->IN", with (!) where its two ends sit on different channels.
## Built by on_topology_changed, printed by apply_feed.
var cord_summary: String = "none"
## Last routing reported to the log, so re-resolving the same wiring is quiet and
## only real changes are announced.
var _last_routing: String = ""
## The headphone jack, on hardware that has one and no phono sockets (the handhelds,
## the Virtual Boy), or null. A 3.5 mm TRS socket, OUT, built by build_phones.
##
## Kept apart from `ports` on purpose. Everything that reads `ports` takes a
## non-empty list to mean "silent until a cord reaches a set", and a handheld with
## nothing in its jack plays out of its own speaker. The jack only takes the sound
## over while its lead reaches something that can play it — see phones_carry_sound.
var phones: TrsPort = null


## Build the headphone jack, where the model says its shell has one.
##
## Deferred by the caller, like the name label: the seat is read off the model's
## meshes, which a detailed shell only has once it is in.
func build_phones() -> void:
	var model := _host.get_model()
	if model == null or is_instance_valid(phones):
		return
	# A console heard through its phono sockets has a jack only where its model says it
	# has both (the Genesis Model 1). A lead from it reaches a sink through AvSource as
	# any of the console's own sockets does; phones_carry_sound stays a handheld's.
	if model.uses_av_ports() and not model.phones_with_av_ports():
		return
	var seat: Dictionary = model.headphone_jack()
	if seat.is_empty():
		return
	var scene: PackedScene = ModelWarmer.take("res://Scenes/Objects/cables/trs_port.tscn")
	if scene == null:
		push_warning("[RetroSystem] trs_port.tscn did not load; no headphone jack built")
		return
	var port := scene.instantiate() as TrsPort
	port.name = "PhonesOut"
	if seat.has("connector"):
		port.take(str(seat["connector"]))
	port.direction = RcaPort.Direction.OUT
	# A detailed shell moulds its own PHONES mouth; the socket's collar drawn over it
	# is a second jack on top of the first. A stand-in has none, so there the collar
	# IS the jack. A seat can say otherwise with `drawn`.
	var drawn := bool(seat.get("drawn", model.has_baked_shell()))
	port.show_jack = not drawn
	_host.add_child(port)
	place_phones(port, seat)
	# With no collar drawn there is no rim 2 mm proud for the handle to stop on: it stops on the SHELL, so the zone
	# goes back onto the face (it stood the handle 1.8-2.5 mm off every detailed handheld, a plug "not all the way
	# in"). `face` is where the shell's face really is along the normal from `position`, measured off the mesh where
	# a seat's figure is not on it (Tools: a ray along the jack's axis at the handle's radius).
	var back := 0.0
	if drawn:
		back = 0.002 - float(seat.get("face", 0.0))
		port.global_position -= port.global_transform.basis.z.normalized() * back
	phones = port
	print("[RetroSystem] %s: headphone jack built, %s (zone %.2f mm off the seat)" % [_host.systemid,
		"the shell draws its mouth" if drawn else "socket drawn", (0.002 - back) * 1000.0])


## The accessory socket a headphone adapter plugs into, on hardware whose sound
## leaves that way instead of by a jack: the Game Boy Advance SP's EXT.2. Seated
## like the jack, off the model's ext2_socket(), with the same {position, normal}.
var ext2: Port = null


func build_ext2() -> void:
	var model := _host.get_model()
	if model == null or model.uses_av_ports() or is_instance_valid(ext2):
		return
	var seat: Dictionary = model.ext2_socket()
	if seat.is_empty():
		return
	var scene: PackedScene = ModelWarmer.take("res://Scenes/Objects/cables/ext2_port.tscn")
	if scene == null:
		push_warning("[RetroSystem] ext2_port.tscn did not load; no EXT.2 socket built")
		return
	var port := scene.instantiate() as Port
	port.name = "Ext2Port"
	_host.add_child(port)
	# The plug's hood stops against the shell, so the zone is ON the face: undo the
	# jack's 2 mm.
	place_phones(port, seat)
	port.global_position -= port.global_transform.basis.z.normalized() * 0.002
	ext2 = port


## Seat the jack: `seat.position` in the MODEL's frame is the panel face, and
## `seat.normal` the face's outward normal there. The socket's own +Z points out of
## the panel and its origin stands 2 mm proud of it, where a seated plug's handle
## stops against the collar (trs_port.tscn).
func place_phones(port: Node3D, seat: Dictionary) -> void:
	var xf := _host.get_model().global_transform
	var n: Vector3 = (xf.basis.orthonormalized()
		* (seat.get("normal", Vector3.BACK) as Vector3)).normalized()
	var at: Vector3 = xf * (seat.get("position", Vector3.ZERO) as Vector3)
	# Any roll will do — a TRS plug is round and has no key — but the up hint must
	# not lie along the normal.
	var up := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	var x := up.cross(n).normalized()
	port.global_transform = Transform3D(Basis(x, n.cross(x), n), at + n * 0.002)


## True while the headphone jack is what this machine is heard through: its lead
## reaches a sink and the machine has no phono sockets of its own. The speaker is
## cut off then, as plugging into the jack cuts it on the hardware.
##
## A lead in the jack whose far end reaches nothing leaves the speaker on. Nothing
## in the room is a pair of headphones, and a cable notifies the machines at its
## ends only once it joins two of them.
##
## The jack need not be `phones`. An SP has none and borrows a PhonesAdapter's,
## whose socket answers get_device() with the SP while it is plugged in, so
## AvSource.resolve finds it among this machine's own; with no phono sockets, a
## sink it reached can only have been reached through a jack.
func phones_carry_sound() -> bool:
	return ports.is_empty() and is_instance_valid(audio_sink) \
		and (speaker_l >= 0 or speaker_r >= 0)


## What this machine is heard through by its headphone jack, or null.
func phones_sink() -> Node3D:
	return audio_sink if phones_carry_sound() else null


## `audio` is the machine's own SystemAudio: a cord moving between sockets has to
## invalidate its gain cache (apply_feed), and nothing else outside the machine
## may reach it.
func setup(host: RetroSystem, audio: SystemAudio) -> void:
	_host = host
	_audio = audio


## Build the sockets a `uses_av_ports` console wears, and let the model seat them
## on its own moulded jacks.
##
## Video and ONE audio channel on mono hardware, where the second socket is the
## whole of its sound. Where that cord lands decides which single speaker plays —
## see on_topology_changed.
func build() -> void:
	var model := _host.get_model()
	# Named for the channel, matching the decks, so a save file reads the same on
	# either kind of hardware.
	const PORT_NAMES := {
		RcaPort.Channel.VIDEO: "VideoOut",
		RcaPort.Channel.AUDIO_L: "AudioLOut",
		RcaPort.Channel.AUDIO_R: "AudioROut",
	}
	var channels: Array = model.av_port_channels()
	# Read off the CHANNEL LIST rather than off the sockets built, because those two
	# stopped being the same thing: a multi-way machine is as stereo as any other and
	# has one hole. Without this the Wii's left cord also fed the right speaker.
	for ch: int in channels:
		if ch == RcaPort.Channel.AUDIO_R:
			stereo = true
	var built: Array = []
	if model.av_ports_are_multi_way():
		# One socket for the lot — an AV Multi Out. Which cord carries which signal is
		# MultiAvPort.channel_for's business from here on; WHICH socket is the model's,
		# because the shell is shared across the Nintendo consoles and the pinout is
		# not. The Wii's is the fallback for a model that claims multi-way and names
		# nothing, so that mistake costs a wrong-shaped hole rather than no picture.
		var path: String = model.av_multi_port_scene()
		if path.is_empty():
			path = "res://Scenes/Objects/system_models/wii/wii_av_port.tscn"
		var multi: PackedScene = ModelWarmer.take(path)
		if multi != null:
			var port := multi.instantiate() as RcaPort
			port.name = "AvMultiOut"
			_host.add_child(port)
			built.append(port)
		else:
			push_warning("[RetroSystem] A/V multi-out scene %s did not load" % path)
	else:
		var scene: PackedScene = ModelWarmer.take("res://Scenes/Objects/cables/rca_port.tscn")
		if scene == null:
			push_warning("[RetroSystem] rca_port.tscn did not load; no A/V sockets built")
			return
		for ch: int in channels:
			var port := scene.instantiate() as RcaPort
			port.name = str(PORT_NAMES.get(ch, "AvOut"))
			port.channel = ch as RcaPort.Channel
			port.direction = RcaPort.Direction.OUT
			_host.add_child(port)
			built.append(port)
	ports = built
	# After add_child: the model places these in world space off its own meshes.
	model.configure_av_ports(built)
	_print_legend(built)
	# Hide the captive lead's own connector. CableAttachPoint carries a PortVisual —
	# the yellow RCA plug that reads as the lead permanently seated in the console —
	# and on a shell like the NES the model parks it right in the VIDEO jack. With
	# sockets there is no captive lead, so leaving it there blocks the very jack the
	# player has to plug into.
	for chan: RetroSystem.VideoChannel in _host.video_channels():
		var visual := chan.attach.get_node_or_null("PortVisual") as Node3D
		if visual != null:
			visual.hide()


## Silkscreen the A/V row: the outlined box, the words under the jacks and the AV OUT
## heading. Console hardware is a source, so every one of these reads OUT.
##
## Stand-ins only, the same rule _place_name_label follows: a detailed shell carries
## its own printing in its texture, and ours would sit on top of it.
##
## Parented to the cabinet rather than to the model, which keeps it out of
## body_aabb() — that walks the body and the model, and a plate merged into it would
## drag the nameplate off the front face.
func _print_legend(built: Array) -> void:
	var model := _host.get_model()
	if model == null or model.has_baked_shell():
		return
	# A multi-way socket gets no phono legend. AvLegend draws a bracket over an audio
	# PAIR and a word under each jack, and a machine with one hole has neither — the
	# Wii prints "AV MULTI OUT" beside its socket instead, from its own model.
	if model.av_ports_are_multi_way():
		return
	var legend := AvLegend.attach(_host, built)
	if legend != null:
		model.configure_av_legend(legend)


## Whether the machine is heard in stereo now: its own sockets say (`stereo`), unless
## it is docked in a unit whose sockets carry it (ExpansionDockAv), whose then do: a
## PC Engine with one RF OUT is heard in stereo from its CD-ROM²'s AUDIO L and R.
func is_stereo() -> bool:
	var unit := ExpansionDockAv.unit_carrying(_host)
	if unit != null and ExpansionDockAv.adds(unit):
		# One more output beside its own (the A520): its own still say.
		return stereo or ExpansionDockAv.stereo(unit)
	return ExpansionDockAv.stereo(unit) if unit != null else stereo


## The S-VIDEO OUT, on hardware whose model has one (svideo_out_jack), or null. An
## SvideoPort, OUT, named "SvideoOut": the S-Video Cable from it to a set's S-VIDEO IN
## carries the picture, the phono AUDIO L / R beside it the sound.
var svideo: SvideoPort = null


## Build the S-VIDEO OUT where the model says its shell has one. Only on hardware that
## wears sockets (asked from beside build), whose routing AvSource reads off all of the
## machine's own sockets: this one is one more VIDEO output among them.
func build_svideo() -> void:
	var model := _host.get_model()
	if model == null or is_instance_valid(svideo):
		return
	var seat: Dictionary = model.svideo_out_jack()
	if seat.is_empty():
		return
	var scene: PackedScene = ModelWarmer.take("res://Scenes/Objects/cables/svideo_port.tscn")
	if scene == null:
		push_warning("[RetroSystem] svideo_port.tscn did not load; no S-VIDEO OUT built")
		return
	var port := scene.instantiate() as SvideoPort
	port.name = "SvideoOut"
	port.direction = RcaPort.Direction.OUT
	_host.add_child(port)
	var xf := model.global_transform
	var n: Vector3 = (xf.basis.orthonormalized()
		* (seat.get("normal", Vector3.BACK) as Vector3)).normalized()
	var up_hint: Vector3 = xf.basis.orthonormalized() * (seat.get("up", Vector3.UP) as Vector3)
	if absf(up_hint.normalized().dot(n)) > 0.99:
		up_hint = xf.basis.orthonormalized() * Vector3.FORWARD
	var x := up_hint.cross(n).normalized()
	var at: Vector3 = xf * (seat.get("position", Vector3.ZERO) as Vector3)
	port.global_transform = Transform3D(Basis(x, n.cross(x), n), at + n * float(seat.get("proud", 0.0)))
	# A detailed shell moulds its own socket; the socket model drawn over it is a second
	# one. A stand-in has none. A seat can say otherwise with `drawn`.
	var jack := port.get_node_or_null("SvideoSocket") as Node3D
	if jack != null:
		jack.visible = not bool(seat.get("drawn", model.has_baked_shell()))
	svideo = port
	print("[RetroSystem] %s: S-VIDEO OUT built (%s)" % [_host.systemid,
		"the shell draws it" if jack != null and not jack.visible else "socket drawn"])


## The Amiga's RGB socket as a lead socket (AmigaRgbPort, "AmigaRgbOut"), or null. Built
## by build_rgb_out on a model whose rgb_out_jack() says where.
var rgb_out: RcaPort = null


## The analog RGB OUT on a model that has one (the Amiga 500's and 1000's DB-23,
## RetroSystemModel.rgb_out_jack): the Amiga 1080 cable and CABLE 1084 take the picture
## from it to a Commodore monitor's RGB input; the sound stays on the phonos. The seat's
## `unit_socket` names the unit that sits on the same connector (the A520, "amiga_rgb"):
## one or the other, never both (share_socket, once that socket is built).
func build_rgb_out() -> void:
	var model := _host.get_model()
	if model == null or is_instance_valid(rgb_out):
		return
	var seat: Dictionary = model.rgb_out_jack()
	if seat.is_empty():
		return
	var path := str(seat.get("scene", "res://Scenes/Objects/cables/amiga_rgb_port.tscn"))
	var scene: PackedScene = ModelWarmer.take(path)
	if scene == null:
		push_warning("[RetroSystem] %s did not load; no RGB OUT built" % path)
		return
	var port := scene.instantiate() as RcaPort
	port.name = str(seat.get("name", "AmigaRgbOut"))
	port.direction = RcaPort.Direction.OUT
	_host.add_child(port)
	var xf := model.global_transform
	var n: Vector3 = (xf.basis.orthonormalized()
		* (seat.get("normal", Vector3.BACK) as Vector3)).normalized()
	var up_hint: Vector3 = xf.basis.orthonormalized() * (seat.get("up", Vector3.UP) as Vector3)
	if absf(up_hint.normalized().dot(n)) > 0.99:
		up_hint = xf.basis.orthonormalized() * Vector3.FORWARD
	var x := up_hint.cross(n).normalized()
	var at: Vector3 = xf * (seat.get("position", Vector3.ZERO) as Vector3)
	port.global_transform = Transform3D(Basis(x, n.cross(x), n), at + n * float(seat.get("proud", 0.0)))
	port.set_meta(&"unit_socket", str(seat.get("unit_socket", "")))
	rgb_out = port
	print("[RetroSystem] %s: RGB OUT built at %s (shared with the %s socket)" % [_host.systemid,
		port.position, seat.get("unit_socket", "<no unit>")])


## The SCART OUT on a model that has one (scart_out_jack), "ScartOut", or null.
var scart_out: MultiAvPort = null

## The socket's bezel stands this far off its panel (scart_port.tscn's note).
const SCART_PROUD := 0.0032


func build_scart_out() -> void:
	var model := _host.get_model()
	if model == null or is_instance_valid(scart_out):
		return
	var seat: Dictionary = model.scart_out_jack()
	if seat.is_empty():
		return
	var scene: PackedScene = ModelWarmer.take("res://Scenes/Objects/cables/scart_out_port.tscn")
	if scene == null:
		push_warning("[RetroSystem] scart_out_port.tscn did not load; no SCART OUT built")
		return
	var port := scene.instantiate() as MultiAvPort
	port.name = "ScartOut"
	port.direction = RcaPort.Direction.OUT
	_host.add_child(port)
	var xf := model.global_transform
	var n: Vector3 = (xf.basis.orthonormalized()
		* (seat.get("normal", Vector3.BACK) as Vector3)).normalized()
	var x := (xf.basis.orthonormalized() * (seat.get("up", Vector3.UP) as Vector3)).cross(n).normalized()
	var at: Vector3 = xf * (seat.get("position", Vector3.ZERO) as Vector3)
	port.global_transform = Transform3D(Basis(x, n.cross(x), n), at + n * float(seat.get("proud", SCART_PROUD)))
	var jack := port.get_node_or_null("ScartSocket") as Node3D
	if jack != null:
		jack.visible = not bool(seat.get("drawn", model.has_baked_shell()))
	scart_out = port
	print("[RetroSystem] %s: SCART OUT built at %s" % [_host.systemid, port.position])


## One connector, two ways to fill it: a lead socket and a unit's socket at the same
## place (the Amiga's RGB: CABLE 1084 or the A520). Whichever holds something switches
## the other off; both empty, both take. Idempotent; called again on every seat and pull.
static func share_socket(lead_port: XRToolsSnapZone, unit_socket: XRToolsSnapZone) -> void:
	if lead_port == null or unit_socket == null:
		return
	var sync := func(_what: Variant = null) -> void:
		if not is_instance_valid(lead_port) or not is_instance_valid(unit_socket):
			return
		var lead_full := is_instance_valid(lead_port.picked_up_object)
		var unit_full := is_instance_valid(unit_socket.picked_up_object)
		var lead_on := not unit_full
		var unit_on := not lead_full
		if lead_port.enabled != lead_on or unit_socket.enabled != unit_on:
			print("[RetroSystem] shared %s / %s: lead %s, unit %s" % [lead_port.name, unit_socket.name,
				"takes" if lead_on else "off (the unit is on it)", "takes" if unit_on else "off (a lead is in it)"])
		lead_port.enabled = lead_on
		unit_socket.enabled = unit_on
	for zone: XRToolsSnapZone in [lead_port, unit_socket]:
		if not zone.has_meta(&"shared_socket"):
			zone.set_meta(&"shared_socket", true)
			zone.has_picked_up.connect(sync)
			zone.has_dropped.connect(sync)
	sync.call()


## Called (through RetroSystem.on_av_topology_changed) by a CompositeCable whenever
## a plug is seated or pulled anywhere on it.
##
## Mono, so there is one audio answer rather than two: the single cord either
## reaches one of the set's speakers or it reaches nothing. Both of this console's
## voices are then played AT that one speaker, which is what a mono feed into one
## input sounds like — two coincident sources sum, no downmix needed.
func on_topology_changed() -> void:
	var feed := AvSource.resolve(_host, is_stereo())
	cord_summary = feed.summary()
	apply_feed(feed.video_sinks, feed.audio_sink, feed.left, feed.right)


## Have every sink file this machine again: lost, then found, so a set it stays on
## works out afresh which of its inputs that is. A sink is otherwise told only when the
## machine arrives or leaves, and a machine whose outputs moved under it while the set
## stayed its sink (docked in a CD-ROM², whose own lead is on another input of the same
## set: ExpansionDockAv) would stay filed on the old input.
func refile_sinks() -> void:
	for sink in sinks:
		if is_instance_valid(sink):
			sink.on_av_source_lost(_host)
			sink.on_av_source_found(_host)


func apply_feed(video_devs: Array[RetroTV], audio_dev: Node3D, l: int, r: int) -> void:
	# The set every single-display consumer means: the wiimote's pointer, the RF
	# channel check, "has the picture moved to a television". The FIRST video sink,
	# and the only one that was ever resolved before.
	var video_dev: RetroTV = video_devs[0] if not video_devs.is_empty() else null
	# The conclusion, not the wiring — RcaPort logs each cord as it lands, this
	# says what they added up to. Picture and sound resolve independently below, so
	# "video=<none> audio=TV" is a real and easily-missed state: the console is
	# heard but never seen, which reads from the room as a dead console.
	#
	# Only on CHANGE. Seating one lead re-resolves the routing once per cord per
	# end, so a plain three-cord hookup would otherwise print this eighteen times
	# and bury the transition that matters.
	var names := PackedStringArray()
	for dev in video_devs:
		names.append(String(dev.name))
	var routing := "video=%s audio=%s  cords: %s" % [
		"<none>" if names.is_empty() else ", ".join(names),
		String(audio_dev.name) if audio_dev != null else "<none>",
		cord_summary]
	if routing != _last_routing:
		_last_routing = routing
		print("[RetroSystem] A/V feed: %s" % routing)
		# A cord bridging two different channels conducts nothing either side can
		# use — video out into an audio in is the classic one, and it leaves a set
		# that plays sound perfectly while showing blue.
		if cord_summary.contains("(!)"):
			push_warning("[RetroSystem] a cord has its ends on DIFFERENT channels "
				+ "(marked !) — it carries nothing. Check the colours match end to end.")
	speaker_l = l
	speaker_r = r
	# The cached pair is keyed on the gains last sent, not on the routing, so a
	# cord moving between sockets has to invalidate it or the new silence (or the
	# new sound) never reaches the mixer. Told rather than inferred: SystemAudio
	# reads the routing through audio_speakers() and cannot see it change.
	#
	# Safe to call here, one line BEFORE audio_sink is assigned, because everything
	# route_changed touches is keyed on the speakers rather than on the set. It
	# must not grow a dependency on _audio_tv(), which is still the old sink at
	# this point; the position follows on the next frame's update_position().
	_audio.route_changed()
	var prev_audio := audio_sink
	audio_sink = audio_dev
	# The PICTURE follows the video cord alone: a lead with only its audio end in
	# leaves the set on its blue no-signal screen, as it would.
	var showing: RetroTV = video_dev
	if showing != video_tv:
		if is_instance_valid(video_tv):
			_host.on_tv_disconnected(null)
		video_tv = showing
		if showing != null:
			_host.on_tv_connected(showing, null)
	# EVERY sink is told, picture and sound alike, because being told is what lets a
	# set work out which of its own inputs this machine is on — and a set that has
	# not been told shows its blue screen no matter what is cabled to it.
	#
	# One sink used to be told, and it was the AUDIO one when there was any: wire
	# the tower's sound to a speaker pair and its picture to a monitor, and the
	# thing that got the announcement was the speakers, which have no screen. The
	# monitor was never told about the machine plugged into it.
	var now: Array[Node3D] = []
	for dev in video_devs:
		now.append(dev)
	if audio_dev != null and not now.has(audio_dev):
		now.append(audio_dev)
	for old_sink in sinks:
		if is_instance_valid(old_sink) and not now.has(old_sink):
			old_sink.on_av_source_lost(_host)
	for sink in now:
		if not sinks.has(sink):
			sink.on_av_source_found(_host)
	sinks = now
	# A sink only pushes its level and its decode at machines whose SOUND lands on
	# it, so the one now carrying the sound has to hear about it even when it was
	# already a sink — a set showing this machine's picture that the white and red
	# cords have just come back to from an amplifier. It was never "found" a second
	# time. An amplifier needs nothing here: it is never a picture sink, so found and
	# lost already cover every move of its own. Optional on the sink side: only a
	# set has it.
	if audio_dev != prev_audio and is_instance_valid(audio_dev) \
			and audio_dev.has_method("on_audio_source_routed"):
		audio_dev.on_audio_source_routed(_host)
	# The headphone lead pulled out of the speakers: a handheld's sound goes back to
	# the set its captive lead reaches, if any, and that set has left its level
	# alone while the speakers had it.
	if ports.is_empty() and audio_dev == null and is_instance_valid(prev_audio):
		for chan: RetroSystem.VideoChannel in _host.video_channels():
			if is_instance_valid(chan.tv) and chan.tv.has_method("on_audio_source_routed"):
				chan.tv.on_audio_source_routed(_host)
				break
