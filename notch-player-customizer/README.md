# Notch Player Customizer

Adds a **Notch player** section below the existing options in **Settings → Ambxst → Notch**. The controls use Ambxst's native settings and save with the rest of the notch configuration when you click the disk icon.

| Setting | Effect | Default |
| --- | --- | --- |
| Show focused app when idle | Turn off to always use your existing **No media display** choice when media is paused or stopped. | On |
| Show artist in the track title | Turn off to show only the track name when the title is visible. | On |
| Show blurred artwork or wallpaper | Turn off for a plain player background. The small play/pause tile keeps its artwork. | On |
| Always show playback controls | Keep the controls visible during playback when the visualizer is hidden. With this off, the track title gives way to the controls on hover. | Off |
| Show visualizer | Replace the track title with a solid mirrored curve during active playback. Bass, mids, and treble use separate theme colors. The curve grows with output volume and rests on a thin line at silence. Hover for controls. Pausing or stopping restores the idle display. | Off |
| Media hover expansion delay | Wait 0–3000 ms before widening the notch on hover. Turn off **Disable hover expansion** to edit this setting. | 1000 ms |

When playback pauses or stops, the notch shows the focused app name or the configured idle fallback. A playing track shows its artist and title until you hover. Hovering reveals play/pause, previous and next when supported, the seek bar, playback mode, and the player icon. Left-click the player icon to cycle players or right-click it to open the player list.

For a quieter idle notch, choose **Custom** under **No media display**, set your text, and turn off the focused app name and blurred background. For quick playback access, turn on **Always show playback controls**. If you prefer seeing the track title, keep hover controls and use a shorter expansion delay.

The visualizer uses the default playback output while the graph is visible and media is playing. It uses the same spectrum analysis as the Lock Screen Customizer and works independently of that mod. It requires Python 3, a PulseAudio-compatible playback monitor, and single-precision FFTW (`libfftw3f.so.3`).

## Install

From the mod collection root, run the following commands, then reload Ambxst.

```sh
ambxst mods install ./notch-player-customizer
ambxst mods enable mnojz.notch-player-customizer
ambxst reload
```

Tested against Ambxst 1.3.15 (`a3b5d977591c`).

## Ambxst updates

Keep the mod enabled under **Settings → Mods**. `ambxst update` reapplies enabled mods as part of its rebuild. If a new Ambxst release changes the patched files incompatibly, update this mod's patch and compatibility range before rebuilding.
