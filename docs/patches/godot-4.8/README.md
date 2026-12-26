# Godot 4.8 patches

RetroXR's engine is upstream Godot 4.8-stable (`6b1d9928da`) plus these commits, in this order, on branch
`retroxr-4.8` of github.com/RetroXR/godot. `Tools/engine/ENGINE_COMMIT` pins its head; every release builds
that commit, not these files. To get it:

```bash
git clone https://github.com/RetroXR/godot && git -C godot checkout "$(cat Tools/engine/ENGINE_COMMIT)"
```

The branch began at 4.8 RC (`a98fd89c1d`), and RC 2, RC 3 and stable were MERGED into it as they came out. So no one
upstream commit takes the whole series: each patch applies to the branch as it stood that day. From upstream, and
checked on 2026-12-25 to give the branch's own files at each step:

```bash
p() { sed -n "$1p" "$R/docs/patches/godot-4.8/series" | sed "s|^|$R/docs/patches/godot-4.8/|" | xargs git am; }  # R: this repo
git checkout -b rebuilt a98fd89c1d && p 1,23
git merge 5ba7e0ac41 && p 24,26          # RC 2
git merge 3977c58c20                     # RC 3: one conflict, shader_rd.cpp; the branch's answer is
git checkout 0deaeb96f5 -- servers/rendering/renderer_rd/shader_rd.cpp && git commit --no-edit
git merge 6b1d9928da && p '27,$'         # stable
```

What each does, and how it differs from its 4.7.2 version, is in `docs/dev/engine-patches.md`.
Dropped against 4.7.2 because upstream has them: the backported fixes, `safe-numeric-constexpr`,
`perfetto-script-tracer`; `etc2-encoder-android` is replaced by `etcpak-android-default`
(upstream's `etcpak_export_templates` option, defaulted on for Android).
