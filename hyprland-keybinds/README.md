# Hyprland Keybinds

Ambxst mod `mnojz.hyprland-keybinds`. **Super + K** opens a compact, borderless window on the focused monitor. The window follows the Ambxst palette and lists the compositor’s live bindings, including mouse and submap bindings. Search by chord, description, action, or submap. Select a row to edit it. Mouse keycaps highlight the button or scroll direction. Press **Escape** to leave the editor or close the window.

## Install

Requires Ambxst 1.3.15, Hyprland 0.57 with a Lua config, and Python 3. Run these commands from the mod directory.

```sh
ambxst mods install "$PWD"
ambxst mods enable mnojz.hyprland-keybinds
ambxst reload
install -m 644 payload/ambxst-keybinds.lua "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/ambxst-keybinds.lua"
```

Add this at the **top** of your Hyprland entry point (`hyprland.lua`), before the modules that define your bindings.

```lua
local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local ambxst_keybinds = dofile(config_home .. "/hypr/ambxst-keybinds.lua")
```

Add this at the **bottom**, after the module imports and any other bind definitions.

```lua
ambxst_keybinds.finish()
```

Run `hyprctl reload`. Press **Super + K** or run `ambxst run keybinds` to open the window. If your config already uses Super + K, move that existing bind in your Lua config to free the chord. The command can also open the list before installing the Lua integration.

## Edit and create

- **Edit** changes the chord and display description for a uniquely identified binding from the default submap, preserving its original Lua action and flags. Bindings created in the window also let you change their action.
- The floating **+** opens the same editor with blank fields. It supports running a command, closing or floating a window, switching or moving a window to a workspace, and toggling a special workspace. Choose **Set Shortcut** to press the keys, or enter a Hyprland combination such as `SUPER + SHIFT + K` or `XF86AudioMute`.
- Shared chords, named submaps, and binds registered outside the integration appear in the list for reference. Hyprland exposes names and descriptions for Lua dispatchers, and callbacks without descriptions appear as Lua callbacks.
- Edits and new binds are stored in `hypr/ambxst-keybinds-state.lua` under your configuration directory. The mod checks for occupied combinations and verifies the binding after reload. If Hyprland rejects the change, the previous state is restored. A reassignment applies while its original chord uniquely identifies a bind and the destination is free.

To remove the mod, delete the two additions from your Hyprland entry point, reload Hyprland, then disable the Ambxst mod and reload Ambxst. You can keep the state file for a future reinstall.

[Hyprland Lua bind reference](https://wiki.hypr.land/configuring/core/binds/)
