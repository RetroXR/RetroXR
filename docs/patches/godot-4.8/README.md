# Godot 4.8 patches

RetroXR's engine is upstream Godot `master` at `a98fd89c1d` (4.8 RC, 2026-12-02) plus
these 24 commits, in this order, on branch `retroxr-4.8` of github.com/RetroXR/godot.
`Tools/engine/ENGINE_COMMIT` pins its head; every release builds that commit.

Rebuild the branch from a clean upstream checkout:

```bash
git checkout -b retroxr-4.8 a98fd89c1d
for p in $(cat docs/patches/godot-4.8/series); do git am "docs/patches/godot-4.8/$p"; done
```

What each does, and how it differs from its 4.7.2 version, is in `docs/dev/engine-patches.md`.
Dropped against 4.7.2 because upstream has them: the backported fixes, `safe-numeric-constexpr`,
`perfetto-script-tracer`; `etc2-encoder-android` is replaced by `etcpak-android-default`
(upstream's `etcpak_export_templates` option, defaulted on for Android).
