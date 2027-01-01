# libVLC for Android, patched

`RetroXR/vlc-godot/libvlc.so` (arm64) is VideoLAN's libVLC 3.7.5 for Android with the changes here. It is LGPL v2.1 or
later, so these are its corresponding source together with the two commits `Tools/build_libvlc_android.sh` names; that
script fetches everything and builds it.

- `0001-mediacodec-configure-the-video-size-...`: a bug of libVLC 3's. With direct rendering off (which an app that
  takes the pictures itself needs) the headset's decoder was set up with a picture of 0x0, refused it, and every video
  decoded in software.
- `0002-android-draw-into-ANativeWindows-...`: `libvlc_media_player_set_android_windows()`. The decoder draws into a
  window of ours (an `AImageReader`'s) and the subtitles come in a second one, each only when it changes, with a call
  that says which part of it has anything on it. `extensions/vlc-godot/src/SurfaceVideo.cpp` is the other end.
- `0003-mediacodec-decode-AV1`: libVLC 3's MediaCodec module has no AV1 in its list, so it always decoded in software. One
  line: a Quest 3 has `c2.qti.av1.decoder`, and what has none still falls to software.
- `0004-avcodec-audio-no-reordering-...`: a crash of libVLC's, still in its master branch (2027-01-01). AAC that is damaged, or
  says so in its own stream, can turn into 29 channels with no layout in the middle of a track; libVLC went on reordering
  them through a table of 9 (`aout_ChannelExtract`, a player's report).
- `0005-avcodec-audio-room-for-every-channel-...`: VLC's own fix from its 3.0.x branch: sound with a layout of more than 9 channels
  wrote past the end of a table on the stack. `ffmpeg -f lavfi -i anullsrc=cl=22.2 -t 4 -c:a wavpack wide.mka` makes such a file, and
  the stock libVLC of the Windows build (3.0.23) crashes on it too.
- `libvlcjni-no-fontconfig.patch`: built without fontconfig, whose configuration the prebuilt library looks for in a
  folder of VideoLAN's build machine. Without its fonts no text subtitle was ever drawn; Android's own font list is
  used instead.

The first, the third and the fourth are worth sending to VideoLAN. The second is RetroXR's own arrangement: libVLC 4 has an API for this.
