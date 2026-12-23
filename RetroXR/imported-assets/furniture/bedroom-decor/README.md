# RETRO XR bedroom decor (seven lamps, three boomboxes, three plants, three clocks, string lights, two frames, a microwave, a kettle, a basket, three toys)

Our own models, built in RetroXR-models `generic/bedroom-decor` (`python build_all.py`, Blender 5.3) from the concept
sheets the owner chose; invented pieces, sizes estimated (that folder's MEASUREMENTS.md). Copy the `*_mobile.glb`,
`*_mobile_lod1.glb`, `*_mobile_lod2.glb` and `*_contract.json` of each piece here; never edit a GLB. The GLBs' own LODs
stay off and the extracted textures import VRAM Compressed on the streaming importer (`texture_import_tests`).

`BedroomDecor` (`Scripts/Objects/decor/bedroom_decor.gd`) reads each contract at run time: `collision` (boxes fitted by
that repo's `tools/collision.py`; a `soft` one is leaves, `Shade` is what a pointer switches a lamp by), `light` and
`switch`, `display`, `hands`. See docs/dev/decor.md.

Textures are drawn in code there, but for the two woods: CC0 1.0 from ambientCG, tinted. The dial numerals and the tuner
scales are set in PT Serif and Arimo (both OFL), baked into the pictures; no font file is shipped here.
