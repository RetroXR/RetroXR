## A console model for expansion_tests' builtin/ group. The suite sets `listed`
## before it spawns each console, and the model reports that list as built in.
extends RetroSystemModelDefault

static var listed: Array[String] = []


func builtin_expansions() -> Array[String]:
	return listed.duplicate()
