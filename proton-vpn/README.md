# Proton VPN for Ambxst

Open the Proton VPN icon on the bar to sign in, connect, and manage the official
Proton VPN CLI. The compact popup follows the active Ambxst theme. The bar icon turns
green when connected and red when disconnected.

## Install the mod

Install the local `proton-vpn` directory from **Ambxst Settings → Mods**, enable
**Proton VPN**, then restart Ambxst. From the root of this repository, the same
steps are:

```sh
ambxst mods install "$PWD/proton-vpn"
ambxst mods enable mnojz.proton-vpn
ambxst reload
```

The mod targets Ambxst 1.3.15 through the 1.3 series and the official
`proton-vpn-cli` package, which provides the `protonvpn` command.

If the command is missing, **Install package** uses Pacman on Arch-based systems,
APT on Debian and Ubuntu-based systems, or DNF on Fedora. On Debian and Fedora it
can add Proton’s stable repository. Your desktop’s Polkit agent handles
administrator authorization. On other distributions the popup opens Proton’s
installation guide. Proton requires NetworkManager and a working desktop
keyring. Close Proton’s standalone desktop app before opening the mod.

## Use the popup

- Sign in with your Proton email or username and password. Follow the popup’s
  prompts if your account uses an authenticator, a recovery code, or a security
  key. The mod passes secrets to the official CLI through a private terminal and
  leaves account persistence to Proton’s keyring integration.
- Use **Connect** for the fastest server or choose a country or city. Open
  **Settings → Connection options** for server IDs, Secure Core, P2P, Tor, and
  Random. The filters apply to quick and location-based connections. City
  matching follows the CLI’s global city-name search. Use a server ID to
  disambiguate a city name shared across countries.
- Open the menu for kill switch, NetShield, port forwarding, custom DNS, IPv6,
  VPN Accelerator, moderate NAT, and anonymous crash reports. The settings
  page reads the CLI’s current configuration and shows which controls require
  a paid plan. Protocol is shown in connection status. The CLI does not expose
  protocol selection or split tunneling as settings. Port forwarding requires
  Proton’s separate port-mapping setup to obtain and maintain the port.
- Use the menu to sign out. The main Connect button works on Proton Free. The CLI
  reserves manual server and location selection, Random, and specialized
  server filters for paid plans. The Free dashboard shows connection controls
  and status. Connect automatically chooses a free server.

If a connection fails after a kernel update and the popup reports missing
modules, restart into the installed kernel and try again.

[Proton VPN CLI documentation](https://protonvpn.com/support/use-linux-cli) ·
[Linux installation documentation](https://protonvpn.com/support/linux-vpn-setup) ·
[Port forwarding guide](https://protonvpn.com/support/port-forwarding-manual-setup#linux) ·
[Proton VPN logo source](https://github.com/ProtonVPN/proton-vpn-gtk-app)
