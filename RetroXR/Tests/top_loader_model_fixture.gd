## A model that loads discs under a lid on a slot-loading platform (the PS3 Super
## Slim's), for the suites. Named by path in a model row (system_tests).
extends RetroSystemModelDefault


func disc_loader() -> int:
	return MediaDimensions.LOADER_TRAY
