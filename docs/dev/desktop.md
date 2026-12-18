# Desktop: the window, and updating

Windows, Linux and macOS builds only; a headset has neither. Source:
`RetroXR/Scripts/Desktop/desktop_window.gd`, `Scripts/Data/update_plan.gd`,
`Scripts/Data/app_update.gd`, `Scripts/UI/spawn_menu/views/update_banner.gd`.

## The window (`DesktopWindow`)

- **Restored once per process**, from `xr_init.gd` (desktop branch) through
  `QualityManager.begin_window_tracking()`. It used to be restored when the spawn menu was
  BUILT, which re-centred the window on every room change; `restore()` has a once-guard now and
  `SpawnMenuGraphicsView.restore_window_state()` only forwards to it.
- **The size goes first, then the mode**, so leaving fullscreen or maximised returns to the size
  the player chose. With nothing saved the window is still `fit()` to the screen: the project's
  2560x1440 default hung off a 1080p monitor.
- **Free resizing**: `Window.min_size` is 800x450 and the tracker (a child of `QualityManager`)
  listens to `size_changed`, waits 0.5 s for the window to hold still, and saves the settled mode
  and size. Only a `windowed`/`borderless` size is saved -- a maximised or fullscreen window
  reports the screen's size, which is not a choice. `settled(key)` is what the GRAPHICS tab's
  Window Mode / Resolution rows follow (skipped while one of their lists is open).
- Modes: windowed, **maximized** (new), borderless, fullscreen (borderless fullscreen, not
  exclusive). `fit()` keeps the shape: a too-wide window is scaled down, never squeezed.
- **Resize through `Window`, never `DisplayServer.window_set_size`.** On X11 the latter resizes
  the real window AND records the new size, so the X server's ConfigureNotify then reports
  "no change" and the `Window` node (the viewport) never hears: a bigger window drawing the old
  picture, cropped, crosshair off to one side (measured 2026-10-20 under GNOME/XWayland: X window
  1500x700, `Window.size` 960x600, no `size_changed`). `apply_size`/`apply_mode` use the root
  `Window`. (A tracker that compared the two every 0.5 s and "healed" a gap was tried and removed:
  a window manager that clamps a size, as GNOME does to the 2560x1440 default on a short screen,
  would have been asked again at every tick -- a resize and a new swapchain each half second.)
  `window_resize_probe`'s "drag" steps call DisplayServer directly to show the desync.
- **A window that fills the screen along one axis may be held maximised on that axis alone**
  (GNOME does it when an edge is dragged to the top), a state the engine neither reports nor clears
  -- it only undoes a full maximise. Asking such a window for 640x480 got 640x1108. So
  `apply_size(key, strict, unstick=true)` (the Resolution row) first maximises and restores a
  window that `fills_screen`, then sizes it; it is a coroutine for that reason. Restore at launch
  does not (a fresh window is clean, and it would flicker at every start). Reproduced with
  `_NET_WM_STATE_MAXIMIZED_VERT` sent from outside: real height 1108 before, 480 after.
- **The window OPENS small** (`display/window/size/window_width_override`/`height_override` =
  1280x720 in project.godot) and `restore()` sizes it afterwards. Opened at the project's
  2560x1440 on a shorter screen, the window manager clamps it and GNOME holds it maximised along
  that axis: the saved width was applied, the height stuck at the screen's, and that wrong height
  was saved back (a launch opened bigger than the one left; the prefs read `1600x1108`).
  `restore()` also unsticks (`apply_size(.., unstick=true)`). With nothing saved the target is
  `DEFAULT_KEY` (2560x1440), fitted to the screen. Verified by watching the window's real X
  geometry: 1280x720 at creation, 1100x700 once restored, saved value unchanged.
- The Resolution row lists the usual sizes of every common shape (4:3, 5:4, 16:10, 16:9, 21:9)
  with the shape beside each (`ratio_label`, tolerance 1.2%, 1366x768 is 16:9).
- **Zoom** (OPTIONS, next to Field of View, desktop only, 1.00-4.00x, starts at 1x, saved as `zoom` in
  graphics_prefs.json): the camera's vertical fov is `zoomed_fov(fov, zoom)`, the TANGENT divided
  by the zoom, so 2x shows half the height and width. Applied by `SpawnMenuController` at start and
  on both sliders; never in a headset.
- **The spawn menu stands further off when zoomed** (`_menu_distance` in the controller): 0.9 m x
  `DesktopWindow.menu_distance_factor(zoom)` = 1 + 0.5 per extra 1x (2x = 1.35 m, 4x = 2.25 m),
  cut short by a ray against layer 1 so it never goes into a wall (the bedroom's nearest wall
  ahead is ~2 m: the probe measured 1.78 m at the first, too-large factors). Desktop only. Tried
  and rejected as too far: 3x at 2x, and the full zoom (2x = 1.8 m).
  `DevTools/room/menu_zoom_probe`.
- **Rotating a held object is the REVERSE of aircraft controls**, on the desktop (middle-mouse
  drag, `desktop_pickup.gd`) and in VR (the free hand's stick on a ray-held object, a LOCAL PATCH in
  `function_pickup.gd` `_compute_ray_grab_rotation`): right yaws the far side left, up pitches it
  down, roll is counter-clockwise to the right. At the player's request; both flipped together.
- Mouse wheel with an object in hand: **wheel DOWN brings it toward you, UP sends it away**
  (`desktop_pickup.gd`, at the player's request). The wheel over the menu scrolls as any list does.
- Wayland compositors may ignore `window_set_size`/`window_set_position`; the saved size is then
  simply what the compositor allowed.
- `Tests/desktop_window_tests` is the arithmetic. How a drag really lands, and how the room
  frames at odd shapes, is `DevTools/room/window_resize_probe` (windowed, **writes the prefs file**:
  run it with a scratch `XDG_DATA_HOME`).

## Updating (`AppUpdate` autoload)

- Checks `https://api.github.com/repos/RetroXR/RetroXR/releases/latest` (`UpdatePlan.REPO`) 8 s
  after launch, unless switched off (ABOUT > UPDATES). Desktop **installed** builds only
  (`OS.has_feature("template")`); an editor run does not nag. `RETROXR_UPDATE_TEST=1` turns it on
  for a manual try.
- Versions compare **numerically** (0.10.0 is later than 0.9.0); a pre-release is older than its
  release; an unparseable tag is never newer.
- The asset is chosen by name from what `release.yml` packs: `RetroXR-win-v*.zip`,
  `RetroXR-linux-x86_64-v*.AppImage`, `RetroXR-linux-arm64-v*.tar.gz`, `RetroXR-macos-*.zip`
  (universal). **Renaming a CI artifact breaks the update for that platform** -- the fallback is the
  release page, and `update_tests` pins the names against a real v0.9.0 answer.
- **Nothing is installed without the player pressing Update** (banner on every menu tab, or the
  ABOUT tab). The download is size-checked and verified against the `sha256` GitHub lists in each
  asset's `digest`; a mismatch deletes the file. **An asset with no digest is never installed in
  place** (the release page instead), and an empty checksum fails verification. A check while READY
  is refused, or it would throw the verified download away.
- Install = `SceneManager.restart_app(relaunch)` with the waiter from `UpdatePlan.waiter_command`:
  it waits for this process to be GONE, swaps the files, and starts the new build whatever
  happened (a failed swap brings the old one back). The room is carried exactly as a mods restart
  carries it. Per platform: AppImage -- the new file is staged BESIDE the old (`<file>.update`) and
  renamed over it; arm64 tarball -- unpacked over the folder; Windows -- `tar.exe -xf` (zip) over
  the exe's folder, `Expand-Archive` as the fallback OUTSIDE tar's `try` (a missing `tar.exe`
  throws rather than setting an exit code), the zip removed only once one of them unpacked it, and
  each relaunch argument quoted for `CommandLineToArgvW` (`UpdatePlan.win_arg`; run for real with
  `tar.exe` off PATH); macOS -- unzipped, old bundle moved aside,
  new one renamed in, rolled back if that fails. A read-only folder, a build that is not an
  AppImage, or no plan opens the release page instead (`install_plan` says why).
- **Inside an AppImage `OS.get_executable_path()` is a path into the image's mount**, which goes
  away with the process. `SceneManager.own_launcher()` substitutes the `APPIMAGE` variable, so a
  mods restart from an AppImage works too (it did not before).
- **`OS.execute("/bin/sh", ["-c", script, "sh", args...])` drops every argument after the script
  on Godot 4.7**; `OS.create_process` does not, and is what the app uses. A test that runs a
  waiter must use `create_process` (`update_tests._run`).
- HUD: `announced` (once per run) puts a toast on `HudToasts`; the banner is where the player
  answers. "Later" hides it for the run, "Skip this version" is saved (`user://app_update.json`).
- **Verified:** versions, asset choice, plans, the Linux AppImage and tarball swap scripts run for
  real, checksum rejection. **OWED:** a real download and swap on Windows and macOS (the scripts
  are checked for shape only), the banner looked at in a headset-less window, and a release newer
  than the running build to try the whole path against.

## The hand (`desktop_pickup.gd`)

### Ray floor placement (2026-11-15)

`RayFloorPreview` is shared by `DesktopPickup` and the local XR Tools pickup fork.
Every pickable exports `ray_floor_preview_default` (false unless its scene/script opts in).
Hold **Alt** (`desktop_floor_preview`) or the **holding VR hand's A/X**
(`floor_preview_button_action`, `ax_button`) to invert it temporarily. The mode is
default XOR button-held, never a latched toggle. Direct hand/caught/FPS holds do not use it.

### Lifting off a touch screen (2026-12-13)

A mouse cannot rise off the glass, so holding **Alt** (`desktop_touch_lift`, its own action; `TouchLift`) makes the
reticle pass over every touch surface without touching it (`HandheldTouchPad`, the Pico's pad, a DS's bottom screen,
`TVTouchSurface`): a press is not taken, a touch already down lets go where it LAST was, and the Pico's cursor stops
following. It stays up until the next press. `pico_tests pad/`.

That and the HOVER (the reticle moving the cursor with nothing pressed) are per machine: the System tab's Touch
Screen section has **Desktop pointer hovers** (`RetroSystem.desktop_pointer`, `TouchFeel.POINTER_*`, saved once set,
reset by "Screen's own feel"). Off is the old behaviour (touch only while clicked, Alt does nothing), the default for
the DS, 3DS, Wii U GamePad and Vita; the Pico's model hovers by default (`desktop_pointer_hovers`). `touch_feel_tests`.

A held poking tool (anything with `poke_tool_tip`: a DS stylus, the Pico's pen, FPS-snap or not) with the crosshair on a
touch surface (anything answering `touch_surface_normal`; a DS's body only where `touch_surface_hit` says its screen was
hit) is drawn AT the crosshair (`_pose_on_touch_surface`, `touch_tool_pose`): tip on the glass while the click is down,
`TOUCH_HOVER_LIFT` (15 mm) off it otherwise or while Alt lifts a hovering pointer, leaning to the lower right. The ray sees
through the held tool (`ray_passes_through`, `resolve_desktop`'s `passes_through`, a local patch in
`function_desktop_pointer.gd`), or the tool would stand in front of the point it touches. `desktop_hold_tests touch/`.

The shader draws a yaw-aligned bounding footprint below the visible object, with
antialiased cyan edges, bright corner brackets, faint fill and a slight shimmer.
A centered arrow points toward the landing pose's authored front (+Z). Its strokes
use the quad's mesh coordinates (+Y maps to +Z), not a guessed UV facing; the
asymmetric cabinet in the visual probe has its screen on that same front side.
`PointerFit.drawn_bounds` excludes hidden stand-ins, hands, outlines and other objects;
the bounds are re-read so model changes and scale changes show immediately. The last
horizontal heading is retained when tipped vertically. A downward body-only query
(World/Pickable/XRPickable, up to 50 m, excluding the held object's subtree) finds the
centre's supporting plane. Floors, furniture and loose bodies qualify, up to 60 degrees.
This rectangle describes the bounding footprint, not stability or full support at an edge.

**Release with a valid footprint places the object there.** `solve` runs again at release,
preserves X/Z, horizontal heading and scale, removes pitch/roll (authored +Y faces
world up), and seats the upright bounds onto the plane with 3 mm clearance. The
footprint describes that UPRIGHT landing, not the tilted held silhouette. A vertical
hold uses the preview's last horizontal heading on release too. Standing a sideways
object up may raise its origin to keep its base above the surface. Ordinary drops
retain their rotation. No destination, modifier off on a default-off object, a mounted object,
or a destination beyond its tether: ordinary release. An engaged socket takes priority.
Visibility fades, but the logical mode (not the fade alpha) controls placement.

Placement happens before release observers run, with zero linear/angular velocity and
the existing freeze policy. Desktop uses a transient `_ray_floor_placing` meta during
`let_go` solely to skip its usual downward wake-up nudge. VR has no GrabDriver; it pushes
the transform to PhysicsServer explicitly and emits its separate `ray_dropped` signal
after pose and velocities are final. The helper is local and is never saved or replicated.

`ray_floor_tests` drives both release paths, real support queries, slope bounds, tether
limits, socket priority and logical visibility; `object_sync_tests` authority cases drive
a real ray release over loopback. `DevTools/room/ray_floor_probe.tscn` is the windowed visual
proof (before/after PNGs in `build_out`; `-- --record` also writes frames for a clip).
The footprint and front arrow were also rendered with `--rendering-method mobile`
on desktop Vulkan (RTX 5070 Laptop), with no shader errors and the same visible
result. This checks the Mobile rendering path, not Adreno or stereo performance.
Physical headset button feel and Quest rendering remain hardware checks, not headless claims.

- **Pulled all the way in, one more notch CATCHES the object into the hand** (`_catch`; wheel up lets it
  back out onto the ray at `MIN_DIST`, the pull-in limit, so one notch in catches it again; it used to
  resume at 45 cm, four notches out). It settles into `HAND_LOCAL` (camera-right 0, down 7 cm,
  40 cm ahead) over ~0.17 s (`ease_in_out`). A **handheld** takes `DesktopPickup.screen_facing_basis`:
  screen (+Y, on every handheld shell) at the eye, top edge (-Z) as upright as the view allows;
  anything else keeps its orientation. Middle-drag still turns it, in the hand's own frame, so a
  switch on a console's edge can be tipped into view.
- **The hand follows the gaze with a SMALL dead zone** (`HAND_DEADZONE_YAW/PITCH` 6/5 deg,
  `HAND_FOLLOW_RATE` 12/s, `follow_toward`), so what is in the hand stays in front of you. It was
  24/18 deg, widened with the object's size up to 60 (`dead_zone_deg`, `HAND_REACH_SLACK`), so the
  crosshair could sweep across a console to a switch on its edge -- but the object then sat well off
  to the side, trailing the view, and the player did not want that (2026-10-22). A control on an edge
  is reached by tipping the object towards you (middle-drag / LT). Do not widen it again without asking.
- **Anything with a screen is held by it, close**, and the hand finds screens the way F11 does:
  `DesktopPickup.screens_of` reads `TvFullscreen.panels_for(device, even_dark=true)` -- one query for a
  handheld, a DS's two, a VMU's LCD, a mod's `fullscreen_panels`. (2026-10-22: the PR added
  `RetroSystem.desktop_hold_focus` / `desktop_hold_basis` beside that query instead, so only a console's
  screen counted, its facing was ASSUMED to be the body's +Y, and a VMU -- whose LCD faces +Z -- was held
  40 cm out like a pad. Both are gone.) `screen_hold` reads each screen off its own node and mesh
  (`_screen_axes`: a QuadMesh faces +Z, top +Y): the held point is the middle of them all, the width the
  widest across its own face, and the facing that of the screen lying flattest on the body, so a
  clamshell is held by its base with its lid leaning back. `screen_hold_basis` turns that face toward
  the eye; `screen_facing_basis` is now its +Y special case, and every shipped handheld's screen is
  built that way, so they turn exactly as before (`desktop_hold_tests screens/`). `focus_distance`
  stands it so the screen fills `HAND_SCREEN_FRACTION` of the view's width, clamped to 14-40 cm.
  A screen is listed lit or not: the VMU's `fullscreen_panels` used to list nothing while dark, mixing
  "has a screen" with "shows a picture", and now lists its LCD as a switched-off handheld lists its
  screen (F11 draws nothing for a null picture). `even_dark` only lists a handheld whose picture is out
  on a TV, which F11 skips. Turning it turns it about that point.
- **An arcade cabinet's monitor is an F11 / focus-mode panel too** (2026-12-08; before, `panels_for`
  listed a RetroSystem's screens only for a HANDHELD, so both did nothing on a cabinet).
  `panels_for` asks a system's MODEL for `fullscreen_panels()` first; `RetroSystemModelArcadeCabinet`
  hands out `ArcadeScreenModule.fullscreen_panel()`, which READS the tube: the picture bound to it
  (board, attract video or still, a cabled machine; null while dark), the shape from
  `GetVideoGeometry` (never the texture's size), the letterbox fit the lerp starts from, and a scope
  game's cut through the optional `region_fn` (a region that moves while the picture is up; F11 and
  `FocusScreen` both follow it). A bank (TX-1) shows its WHOLE frame. A morph frees the monitor under
  the picture: F11 asks for the panels again, focus mode leaves. `screens_of` stays HANDHELD-only, so
  the hand never turns a carried cabinet glass-first. In a headset, focus mode HIDES the cabinet
  (`FocusMode._body_in_the_way`: kept, it stood between the player and the screen), with what it was
  built with (captive guns, gear) unless a hand holds it; a pad in a front socket is kept. Guns still
  aim at the real cabinet's glass, not the floating screen, as at a TV. `tv_fullscreen_tests arcade/`,
  `focus_mode_tests arcade/`. A headset and a real game OWED.
- **F11 and focus mode silence the ROOM's own sound** (2026-12-16): the Starlight Arcade's rain and hum
  and the Chicago storm's wind play on a runtime `Ambience` bus (`RoomAmbience.adopt`, in each room set's
  audio builder); `TvFullscreen._block` and `FocusMode.enter`/`leave` take and give back a hold that mutes
  it, counted per holder so either may end first. A new room's ambient player must be adopted, or it keeps
  playing over the picture. Machines, TVs and speakers are never on that bus. `tv_fullscreen_tests ambience/`,
  `focus_mode_tests ambience/`. Not listened to in a headset yet.
- **Pointing at a CONSOLE is pointing at its TV** (2026-12-17): F11, and focus mode's right stick in a
  headset, take a console with no screen of its own to the set its picture is on
  (`TvFullscreen.picture_device`, from `RetroSystem.connected_tv`, set only while the picture IS on that set;
  "has no picture" when it is on none). A handheld, a cabinet and a TV are themselves. Not in
  `device_from_node`, which the desktop hand also uses to hold a thing by its screen. `tv_fullscreen_tests console/`.
- **F11 while the real keyboard types on a machine** (2026-12-17). Godot hands a key to
  `_unhandled_key_input` BEFORE `_unhandled_input`, so `PhysicalKeyboard` (and a held RetroKeyboard's F3
  capture), which passed on every key libretro has a code for, ATE F11: fullscreen never opened while a
  keyboard was bound. Now both ask `PhysicalKeyboard.f11_passes` first: F11 goes on to fullscreen unless the
  machine keeps it, and Ctrl+F11 always does. The machine keeps it with the System tab's **"F11 Goes to the
  Game"** (`RetroSystem.f11_to_game`, off by default, saved as `f11_to_game` only when on, shown on machines
  that offer the keyboard); TvFullscreen also steps aside for it (`f11_is_game`). A DOS game that needs F11
  is what the switch is for. `tv_fullscreen_tests console/` (the core's side caught by `core_key_sink`,
  RETROK_F11 292). A real core and a headset OWED.
- **A book or comic caught into the hand is held by its FACE, to fit the view** (`desktop_hold_face`, a duck-typed hook
  `_catch` asks when there is no screen; `PDFBook` implements it): in the middle of the view, as near as it can stand
  with `HAND_FIT_FRACTION` (88%) of the width AND of the height to spare, so the whole spread shows with a border
  (`fit_distance`: whichever of width / height fills first; no nearer than `HAND_FOCUS_MIN`, no further than
  `HAND_FIT_MAX` 1.5 m), its front to the eye and its top edge up (`screen_hold_basis` on the face's normal +Z and up +Y --
  a book stands upright in its own frame, spine at x = 0). The face is read off the SIZES, not the meshes: shut it is the
  cover (right of the spine), open the whole spread, on the last page the back cover, so a page in flight does not move
  the hold; `book_tests hold face/` holds the numbers to what the meshes draw. **Opened, shut or resized in the hand it is
  refitted** (`desktop_hold_stamp` moves, `_refit_face`: eased from where the book is, the held point kept, so nothing
  jumps). The same hook is open to any flat thing: return `{center, width, height, normal, up}` in the object's own space.
  **The fit is MEASURED, not trusted** (`_measure_fit`): once the book has settled (and the player has not turned
  it) the face's four corners are projected through the real camera and the distance is scaled by what they cover
  against `HAND_FIT_FRACTION` (85%), up to `FIT_PASSES` times, logged as `[Desktop] <name> fit N: fills X% x Y% ...`,
  so a book that is too small or too far is read from the log instead of guessed at (the field of view, a world
  scale and the face's own size are all assumptions otherwise). **And it is held by its OUTER EDGES**
  (`PDFBook.desktop_reading_grips`, which `_flop_grips` answers with for a book in a desktop hand): an open spread
  has a grip at each side, a shut book at its cover's free edge, so `BookFlop` holds the pages out as a reader's two
  hands do and they no longer hang from the gutter (`book_tests reading grips/`).
  Owed: how it reads in a window (the proof is a photo), a book at a very different aspect, a Quest has none of this.
- **Anything without a screen** is held a little below the line of sight: something small comes in
  until it fills `HAND_OBJECT_FRACTION` (40%) of the view's width, no nearer than 14 cm and no further
  than `HAND_LOCAL`'s 40 cm (`object_distance`; everything used to sit at 40 cm whatever its size), and
  something bigger than `HAND_ROOM_REACH` further off in proportion, as before. A console held close
  reaches ~36 deg from the held point, far outside the dead zone: its edge controls are reached by
  tipping it, not by looking across it. `hold_probe -- --vmu` / `--sys=gbc --catch-only` photograph
  the two side by side (2026-10-22: both 0.140 m, the VMU's LCD facing the eye, connector up).
- **A control on the held object lights when the crosshair passes near it**, even where the ray meets
  the object's shell first (`InteractionResolver.assist_held`, called from the pointer's
  `resolve_interaction_target`): the ray's closest approach to the control's mesh bounds
  (`desktop_aim_mesh`, on `VRSlider` and `VRButton`; `ray_box_gap`, a ternary search) within 1.25 deg
  of view or 3 mm. Where the ray reaches the control itself nothing changes.
- **A held object is let go when left comes back UP, not when it goes down** (`_drop_armed`), and not at
  all if the press began on a control (`_crosshair_on_control`: the pointer's own resolved target is
  something activatable). So a press on a held console's power switch works the switch and the hand
  keeps the console. The pointer drives the switch itself (it polls `trigger_left`); this script only
  decides about the drop.
- **A control's box is not its aim.** `VRSlider` is an Area3D whose box is the knob mesh grown 2 cm for a
  fingertip; the resolver took the ray hitting that box as "on the switch", lit it with the crosshair
  ~50 px away (at 45 cm, 2x zoom), and the same box blocked what lay behind. `accepts_pointer_ray`
  (new beside `accepts_pointer_at` in `InteractionResolver._accepts_pointer`) tests the RAY against the
  knob mesh grown by `DESKTOP_AIM_MARGIN` (4 mm, divided by the knob's own scale: the margin is in
  metres, the mesh is scaled). Other controls (`VRButton`, `VRKnob`, `VRHinge`) are NOT yet tightened.
- **A seated cover is taken off through the box of the thing it covers** (2026-12-14,
  `InteractionResolver.COVER_DEPTH` 20 mm, `_cover_on`): a cover in one of the object's own CoverSlots
  slots, met by a ray coming at its outer face (the slot's +Y) within 20 mm of where the ray met the object,
  wins. A mod's shell lays its cover flush with the case, and the case's grab and pointer boxes stand proud
  of it: the TurboExpress's battery cover lay 12-15 mm under its body box and the Saturn's battery door 5 mm,
  and neither could be pointed at. From behind (through the object) the object stays the answer. The same
  object met again on another of its own surfaces is now seen past at ANY depth (it ended the walk 6 mm in,
  where a handheld's body box stands proud of its pointer box), and `MAX_STEPS` is 16 (a handheld's back holds
  a cover slot, six cell slots and a socket's reach). `cover_slots_tests ray/`; with the packs,
  `DevTools/room/desktop_reach_probe` (windowed; `--only=turbo|saturn|coleco`, the ColecoVision's pads in its
  well too: a 84-ray grid, 7 of them reached the pad before its well was carved open, 84 after).
- **One notch past the pull-in limit catches it, no resistance.** A version made the player scroll three
  notches (push-back, shiver, pad buzz) so a long scroll would not grab by accident; it was tried and the
  player did not want it (2026-10-21), so it is gone. Do not bring it back without asking.
- **Scroll in again while it is IN the hand and the pose is squared up** (`_reset_hand_pose`): the
  console turned to see its power switch comes back to screen-to-eye, still held.
- **Nothing with a screen is held by its visual centre** (`_catch` falls back to `visual_bounds`, a little
  below the line of sight at `HAND_LOCAL` scaled by `radius / HAND_ROOM_REACH` so a big thing is held
  further out, like a cable at arm's length) rather than its origin.
- **The dead zone used to be measured to the NEAR edge** of the held thing (gone with the size-widened
  zone, 2026-10-22): measured to its middle, the hand kept running away from a gaze that was on a tipped
  switch. With the small zone the object follows the gaze and a switch is tipped to the crosshair.
- **Left held on the object and dragged turns it**, with Options > Left-Drag Turns Held Object on
  (`AppPrefs.left_drag_turn`, off by default; off, the press only drops and the mouse looks round)
  (`_turn_held`, shared with the middle button): past
  `CLICK_DRAG_PX` of travel the press stops being a click-to-drop (`_left_turning`, the release lets go of
  nothing); a press with no travel still drops on release, a press on a control still works the control.
  `DesktopPickup.left_drag` (static) is true from such a press to its release and `MovementDesktopTurn`
  ignores the mouse meanwhile -- without it the camera turned with the object (it asks the same way about
  the middle button). Objects whose plain click is their own (`desktop_shift_drop`, the light gun) are left
  out. `hold_probe --leftdrag`; note a synthetic motion event's `relative` is scaled by 0.1 in a probe, send 80.
- **Turning a held object lights, never presses** (`DesktopPickup.is_turning()`: held, not FPS-snap, middle
  down, `_left_turning` or `_off_turning`). The pointer keeps resolving during the turn, so the controls and
  parts the turn sweeps under the crosshair light as they pass and the player sees what is interactable;
  `function_desktop_pointer._button_pressed` refuses any press while `is_turning()`. (Once the pointer was
  switched off for the turn instead, because a left click mid-turn went to whichever control the angle left
  there, 2026-10-25; the press guard closes that without hiding the hover.) A
  left press during a middle turn is swallowed: neither a drop nor a press. Nothing held, the pointer
  is untouched. `desktop_hold_tests turning/`.
- **Held out on the ray, the object's own controls are out of reach** (`DesktopPickup.on_ray()`: held,
  not FPS-snap, not caught; the pointer drops any target `InteractionResolver.on_held` and skips
  `assist_held`). Not only a turn: whatever angle it hung at decided which switch the crosshair met, and
  the click meant to drop it worked that switch instead (2026-10-25). Catch it into the hand (scroll in)
  to work its switches; anything else in the room still answers the pointer. `desktop_hold_tests ray/`.
  **Near the eye it is aimed at again**: the pointer asks `DesktopPickup.aims_past_held()` (on the ray AND further
  than `NEAR_CONTROLS_DIST`, 0.35 m), so an object scrolled close on the ray, turned to show its cartridge or its power
  / volume switch, works THAT part on a click, as when caught. Further out a click still only puts it down.
  **A press on one of those controls waits for the button to come up** (`DesktopPickup.defers_press`, the pointer's
  deferred press): released without travel it is the control's click; dragged past `CLICK_DRAG_PX` it turns the held
  object (`cancel_deferred_press`) and the control is never pressed, so a cartridge or switch under the crosshair can
  always be turned away from. The same for the stowed object's controls while the right button is down. Controls
  elsewhere in the room are pressed at once, as before (a slider on a panel still drags).
  **Anything ATTACHED to it** (`DesktopPickup.part_of`: whatever a snap zone inside the held object holds -- a cartridge,
  a cable's plug in a `Port`, a pad in its port, a cell in a `CellSlot`, a cover, an expansion unit -- or a pickable
  that is a node under it, as a disc seated in a `MediaTray`) is lit as anything grabbable is, and a click on it (no drag) puts the holder in the
  off hand and takes the part out into the main hand (`_take_part`); with the off hand full nothing happens and the
  log says so. Before, the part was not a control, so the click dropped the whole console.
- **A control under the crosshair is the only thing lit**: `PickableHighlight.set_suppressed`, driven by
  `_dim_held_outline`, turns the held object's yellow outline OFF while the pointer is on one of its
  controls. Left on, the console's outline read as the thing aimed at and the switch's own green ring
  was hidden under it (measured: with the console's overlays hidden the ring shows; a separate stencil ref
  for widgets did NOT fix it, so that was reverted).
- **Shift + left-click on a held object is VR's trigger** (`DesktopPickup._has_desktop_action`): the press
  calls its `action()` and the release its `action_release()`, the same calls `FunctionPickup` makes on any
  held pickable for a controller's `trigger_click`, and it stays in the hand (`_action_armed`; a lost release
  is ended by `_clear_stale_left`). A plain click drops it and a left-click picks it up, as before. An
  FPS-snap or `desktop_shift_drop` object keeps Shift+click as its drop (its plain click is its own, so that
  is the only drop it has) -- read off the PROPERTY, so also while it is held to inspect: `_is_fps_snap()` is
  false then, and testing it lost the inspected light gun / Wii Remote / TV remote their drop. Before this (2026-10-27) Shift+click dropped everything; nothing shipped wired
  `action()` then, so only objects that use it (a mod prop such as `xenu.robotgamer`) noticed.
  `desktop_hold_tests action/`.
- **The off hand (right click, 2026-12-08)**: a TAP stows what the main hand holds to the side of the view (left,
  right with Options > Left-Handed, `AppPrefs.left_handed`) and frees the main hand to take something else; with
  something stowed a tap SWAPS, and with an empty main hand it takes the stowed thing back (caught). HOLDING the
  button past `PEEK_HOLD_S` (0.25 s) PEEKS: the stowed thing glides to the middle of the view as a caught object
  (so a stylus in the main hand can touch its screen; the main hand's object does not move by itself) and goes back to
  the side on release, swapping nothing. Where it stands is `_off_pose`: its held point at `OFF_HAND_X` to the
  side, **pulled in so its far edge is at 85% of the way to the view's edge** (`_off_lateral`), never more than the
  view allows; it follows the gaze with the hand's own dead zone.
  - **While the right button is down the mouse MOVES THE STOWED OBJECT wherever you want in the view, never the main hand's**
    (`_move_peeked`: one pixel of travel is one pixel of its picture at its depth, out to the very edge of the view; moving
    at once is a peek at once, no 0.25 s wait) and the wheel moves it nearer / further (`_peek_wheel`: up away, down
    nearer; it replaces the scroll that would catch / release the main object). The view stands still for as long as the
    button is down with something stowed (`DesktopPickup.right_drag`, read by `movement_desktop_turn.gd` as `left_drag`
    is), whatever the main hand holds. **The left button works the stowed thing's controls as it does any object's**: open
    and close a case (its lid), click the disc inside it to take it into the free main hand, drop a disc held in the main
    hand onto it. **Left held as well, not on a control, the mouse TURNS the stowed object** (`_off_turning`,
    `_turn_off`: yaw / pitch, roll with Shift, in its own frame as a caught object is turned) and it stays where it is;
    the pointer aims at nothing meanwhile (`is_turning`), the main hand's object neither turns nor drops, and the left
    release ends the turn. **Released with one of the two on its seat on the other** (a cartridge over the stowed
    console's slot, a plug over its port, or the stowed thing over the main one's: the snap zone's preview is showing,
    `RayFloorPreview.socket_engaged`), the right button's release LETS GO of that one and it snaps in
    (`_seat_on_release`), rather than the stowed object going back to the side and pulling them apart. The stowed object goes back to the side when the right button comes up, and the offset is reset at the
    next peek. This went round three times (the mouse moving the stowed object, then the main hand's, then the stowed
    object again, 2026-12-10): the player's aim is a case held still in view with the other hand free to work it.
    Whether a disc then goes IN the case is the snap zones' business, not this script's (OWED: tried with a real disc and case).
  - **Nothing is ever re-picked.** `_hand_pivot` is whichever of the two `DesktopHandPivot`s holds the MAIN object (or
    is idle); stowing and swapping change WHICH pivot that is, so each object keeps its pivot and no `grabbed` /
    `released` fires twice (hints, `_desktop_held`, input capture all hang off them). A pivot reports its release
    with itself (`_wants_self`, `_on_hand_dropped`), so an object let go from outside (a snap zone) empties the right hand.
  - **The stowed object wears a badge**: a yellow outline hand (`OFF_BADGE_SVG`, drawn as the InputPrompts glyphs are and
    tinted with the ray's yellow; a left hand, mirrored with Left-Handed) centred just above its top edge as seen
    (its mesh bounds against the view's up, `OFF_BADGE_GAP` over it), drawn over everything at a fixed screen size (`_place_off_badge`). Gone when the off hand is empty.
  - What the off hand keeps about its object is an `OffSlot` (focus, orientation in the hand, pose to glide from).
    `is_holding()` stays the MAIN hand only, so spawn-into-hand goes to the free hand; `is_off_holding()` /
    `off_held_object()` / `DesktopPickup.off_hand(obj)` (meta `desktop_off_hand`) say what is stowed. A stowed object
    cannot be grabbed again (`_grab_target`).
  - **A stowed handheld or pad gets no keys**: `propagate_call("desktop_off_hand", [on])` reaches the input scripts
    (`handheld_input`, `retro_controller`, `vmu_input`), which clear `_desktop_held` and set it again on the way back
    (`_off_muted`, reset on a drop). Anything new that reads `_desktop_held` must do the same.
  - **Not taken** when the main hand holds an FPS-snap object (the light gun, a Wii Remote: aimed, not stowed) or a
    `desktop_shift_drop` one (a mouse, a drumstick: the right click is theirs), or one held to inspect; the click then
    goes on. With both hands empty it goes on too.
  - **Left-handed** also mirrors the FPS-snap slots (`_fps_local`: the light gun / Wii Remote lower LEFT, the Nunchuk's
    companion lower right).
  - The stowed object's controls get no pointer help (`assist_held` is for the MAIN object); while peeking they are
    aimed at like any object's. Gamepad binding is OWED (the hint row `off_hand_desktop` shows the mouse glyph);
    netplay of the stowed object and the feel in use are OWED. `desktop_hold_tests offhand/`,
    `DevTools/room/hold_probe --offhand [--lefty]` (windowed, stills).
- `Tests/desktop_hold_tests` is the pure part; `DevTools/room/hold_probe --scenario` (windowed) is the
  catch -> tip -> aim -> press -> release -> look away -> click run, with the printed truth.

## The loading screen off a headset (`loading_panel.gd`)

Not in a headset it is a flat screen: a `CanvasLayer` (layer 130, OVER the crosshair at 128 so the crosshair does not float on it)
with its own curtain on a layer of its own (129: unscaled, anchored to the viewport, since a launch
resizes the window after this is built and a script-sized curtain left the room showing outside the
old size for a frame; the content refits on `Viewport.size_changed`), centred, scaled with the window (1x at 720 px tall, 0.5-1.5x). The 3D `Screen` and `Curtain` stay
in the scene, hidden there: LoadingRig, LoadingOverlay and their tests drive those nodes, and a headset
still shows them. A CanvasLayer is not hidden by its Node3D parent, so `visibility_changed` mirrors
`visible` onto the layer (suspend/resume). `DevTools/room/loading_2d_probe` photographs it.
