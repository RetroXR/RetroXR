## C1351Mouse -- Commodore's 1351 mouse, for the Commodore 64 and 128's CONTROL PORTs.
##
## Everything that makes a mouse a mouse (the sticky surface, the deltas, the cord, the port
## handshake, the settings panel) is RetroMouse's. What the 1351 does differently:
##
##   * it has TWO buttons: left is the joystick's fire line, right the POT line; no middle;
##   * it plugs into the Atari DE-9 port (systemid "c64": Connectors.CONTROLLER_PORTS makes
##     that "de9_controller", the port the 64 and the 128 both have), so it is offered on
##     both cards and fits both;
##   * VICE reads a 1351 only when the core is told one is on a port, and reads it on the
##     core's FIRST libretro port whichever CONTROL PORT it is in: the machine pins
##     `vice_joyport_type` "3" (Mouse (1351)) and `vice_joyport` to the port it is plugged
##     into (ForcedCoreOptions.vice_mouse, from RetroSystem.c1351_port), and this mouse
##     reports on libretro port 0 (_report_port).
##
## Its shell is primitive boxes at the real mouse's sizes (RetroXR-models
## commodore/c128/mouse-1351: 66.7 x 25.4 x 125.9 mm, the cord leaving the -Z end): a mod
## dresses it through ModApi.dress(&"C1351Mouse", ...), replacing MouseVisual/Model, moving
## MouseVisual/CableAttachPoint to its CordExit and setting `plug_mesh_path`, exactly as
## xenu.snesmouse dresses the SNES mouse. Its buttons are found by name (LeftButton,
## RightButton) anywhere under MouseVisual.
class_name C1351Mouse
extends RetroMouse

## The libretro port VICE reads a mouse on: the one its `vice_joyport` CONTROL PORT is
## driven by (libretro-mapper.c: libretro port 0 drives the selected port).
const VICE_MOUSE_PORT := 0


## The control port it is plugged into on its computer (0 = CONTROL PORT 1), or -1.
func control_port() -> int:
	return get_port_index()


## Plugged in or pulled, the machine re-pins VICE's joyport options (deferred: the port's
## record of what is in it is written around this call).
func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	super(system, port_index)
	_tell_host(system)


func on_unplugged() -> void:
	var was := _connected_system
	super()
	_tell_host(was)


func _tell_host(system: Node) -> void:
	if is_instance_valid(system) and system.has_method("refresh_vice_mouse_option"):
		system.call_deferred("refresh_vice_mouse_option")


## Two buttons: nothing to press for a middle one.
func _poll_buttons() -> int:
	return super._poll_buttons() & ~MOUSE_BTN_MIDDLE


## The deltas and buttons go to libretro port 0 whichever CONTROL PORT it is in (the core
## drives the selected port from there). RetroMouse's own report is replaced: the same
## arithmetic, the one port changed.
func _process(_delta: float) -> void:
	var buttons := _poll_buttons()
	_click_haptics(buttons)
	_animate_buttons(buttons)
	if _connected_system == null or _port_index < 0:
		return
	var move := _accum * sensitivity + _carry
	_accum = Vector2.ZERO
	var dx := int(move.x)
	var dy := int(move.y)
	_carry = move - Vector2(dx, dy)
	var port := _report_port()
	if NetworkManager.netplay_route(_connected_system, port,
			{"btn": buttons, "alx": dx, "aly": dy, "arx": 0, "ary": 0, "drain": true}):
		_last_buttons = buttons
		return
	if dx != 0 or dy != 0 or buttons != _last_buttons:
		_connected_system.get_libretro_node().SetMouseState(port, dx, dy, buttons)
		_last_buttons = buttons


## The libretro port this mouse's moves are reported on.
func _report_port() -> int:
	return VICE_MOUSE_PORT
