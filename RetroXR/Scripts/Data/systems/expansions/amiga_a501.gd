## Commodore A501 -- the Amiga 500's 512K RAM expansion, in the trapdoor under the computer.
##
## A card in the A500's own bay (row `socket` "amiga_trapdoor": RetroSystemModelAmiga500
## places it behind the trapdoor in the computer's floor, its cover the trapdoor's, the
## card lid down; the cover goes back on over the seated card, `under_cover`). Seated, the
## computer is PUAE's "A500 (v1.3, 0.5M Chip + 0.5M Slow)", not the bare "A500OG"
## (ForcedCoreOptions.puae_machine: puae_model and puae_bogomem_size). The core reads the
## model at load, so a card seated or pulled takes effect at the next power-on. Its
## battery-backed clock is not modelled.
extends RefCounted

const ID := "amiga_a501"

const ROW := {
	"label": "A501 512K RAM Expansion",
	"host": "amiga",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "amiga_trapdoor",
	# RetroXR-models commodore/amiga500/a501: its GLB's bounds, 92.6 x 14.2 x 151.3.
	"size": Vector3(0.0926, 0.0142, 0.1513),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "amiga_a501",
	# The trapdoor cover goes back on over the card, as Commodore's does: on, the card
	# cannot be taken out until it is off again.
	"under_cover": true,
}


const BOOT := {}
