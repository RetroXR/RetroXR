## A Commodore 1702's inputs on a plain box, for av_tests ychroma/ and mod_tests tvshell/:
## the front VIDEO / AUDIO a Composite input the set calls plain "COMPOSITE", the rear
## LUMA, CHROMA and AUDIO the LUMA/CHROMA input (TvInputKinds "luma_chroma"), its R jack
## tucked away as the 1702 mod does. Registered as a mod shell by the suite, so a set
## wearing it is saved and restored with the same inputs.
extends RetroTVShell

const _B := Basis(Vector3(1, 0, 0), PI)

## Each rear jack, in the kind's PANEL order: LUMA, CHROMA, AUDIO (L), the tucked R.
const LUMA := Vector3(0.06, -0.12, -0.19)
const CHROMA := Vector3(0.03, -0.12, -0.19)
const AUDIO := Vector3(0.06, -0.15, -0.19)
const TUCKED := Vector3(0.06, -0.12, -0.14)


func input_layout() -> Array:
	return [
		{"kind": "composite", "osd": "COMPOSITE", "at": Transform3D(_B, Vector3(0.15, -0.12, -0.19))},
		{"kind": "luma_chroma", "at": Transform3D(_B, LUMA),
			"poses": [Transform3D(_B, LUMA), Transform3D(_B, CHROMA), Transform3D(_B, AUDIO),
				Transform3D(_B, TUCKED)]},
	]
