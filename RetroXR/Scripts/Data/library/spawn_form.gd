## SpawnForm — what a game spawns AS, asked once for the press and for the tile.
##
## A press and a tile's picture each decided this for themselves, and parted:
## the press knew an arcade game's CHD and a NAOMI GD-ROM game for the discs
## they are while the picture asked only whether the SYSTEM is a disc system,
## and a tile showed a game's case when it had the art for one while the press
## gave a case when the games toolbar said cases. So a tile could stand a thing
## in its box that the press on it did not make. Both ask here now.
##
## Statics over plain values only: nothing of the menu, nothing in the tree.
class_name SpawnForm
extends RefCounted


## Is this file an arcade game's disc (its CHD), not its board (the zip)?
static func is_arcade_disc(systemid: String, rom_path: String) -> bool:
	return ArcadeDiscs.applies(systemid) and ArcadeDiscs.is_disc_path(rom_path)


## Does `rom_path` spawn as a disc: a disc system's game, an arcade game's CHD,
## a NAOMI GD-ROM game (its disc for the drive; the key chip is its own button).
static func is_disc(systemid: String, rom_path: String) -> bool:
	return MediaForm.kind_for(systemid, rom_path) == MediaForm.KIND_DISC \
		or is_arcade_disc(systemid, rom_path) \
		or NaomiGdRom.is_gd_game(systemid, rom_path)


## Is a game with a case (`has_case`) given, and so shown, IN its case by the
## press on its picture? The games toolbar's button says discs or cases
## (AppPrefs.tile_spawns_disc); the other form is the tile's corner button.
## Whether the case has art to wear is not asked: a press makes the case either
## way, plain where the game has no art.
static func case_first(has_case: bool) -> bool:
	return has_case and not AppPrefs.tile_spawns_disc
