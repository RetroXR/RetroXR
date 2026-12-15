## SuperScopeReceiver — the Super Scope's infrared receiver (SNS-014), a
## primitive stand-in. From the photographs and Wikipedia (docs/dev/super-scope.md):
## a light grey box about 6.4 x 6.4 x 2.5 cm, a dark oval window across its front,
## and a Super NES controller cord out of its back. It goes in the console's
## SECOND controller port and stands on top of the television, its window toward
## the player.
##
## It is what the console sees. Its cord's plug is a light gun to the socket
## (device type 4) and is announced by NAME (`device_names`): snes9x lists the
## SuperScope on its second port alone, so a receiver in the first port is
## announced as nothing (`strict_device_names`, SystemPorts.core_device_id) and
## says so, as the console reads no Super Scope there either.
##
## It decides nothing. The scope (SuperScope) pairs with the nearest seated
## receiver and sends the gun's state down this receiver's port while the
## infrared reaches it; this end only says where it is and which way its window
## looks. Its frame: the origin under the middle of the box, +Y up, the window on
## the -Z face, the cord out of +Z.
##
## Its code is IrGunReceiver's (the shared receiver of a cordless infrared gun);
## this class is the name the Super Scope's pairing, saves and mods look for.
class_name SuperScopeReceiver
extends IrGunReceiver
