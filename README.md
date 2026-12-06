# Caelestia Pods

[![Last Commit](https://img.shields.io/github/last-commit/geo2x/caelestia-pods?labelColor=101418&color=9ccbfb)](https://github.com/geo2x/caelestia-pods/commits/main)
[![Stars](https://img.shields.io/github/stars/geo2x/caelestia-pods?labelColor=101418&color=b9c8da)](https://github.com/geo2x/caelestia-pods/stargazers)
[![License](https://img.shields.io/github/license/geo2x/caelestia-pods?labelColor=101418&color=96f1f1)](LICENSE)

Battery and noise control for AirPods and Beats on [Caelestia](https://github.com/caelestia-dots/shell).
Open the case next to your computer and a card slides up with the battery of each bud and the case,
like on an iPhone. Once the buds connect, the same card switches noise control.

<p align="center"><img src="docs/card.png" width="400" alt="Caelestia Pods card"></p>

The card takes its colours, fonts and rounding from your Caelestia scheme, so it follows your
wallpaper. Change modes from the buds themselves and a small pill drops in at the top of the screen.

<p align="center"><img src="docs/mode.png" width="190" alt="Noise mode pill"></p>

## Features

- Left, right and case battery with charging state
- Off, Transparency, Adaptive and Noise Cancellation, whichever your model has
- Pops up when you open the case, when the buds connect, and when you drop them into an open case
- Connect and disconnect from the card
- A `pods` command for scripts and keybinds

## Supported headsets

I test on Beats Studio Buds. AirPods (1st gen to AirPods 5), AirPods Pro, AirPods Max and the
Beats models listed in [`podsd/models.py`](podsd/models.py) speak the same protocol. If yours
misbehaves, open an issue with the output of `pods json`.

## Requirements

- Caelestia shell (Quickshell with the `Caelestia.Config` QML module)
- BlueZ and Python 3.11+ with PyGObject
- A systemd user session

Arch:

```sh
sudo pacman -S --needed python-gobject bluez bluez-utils
```

Debian / Ubuntu:

```sh
sudo apt install python3-gi bluez
```

Pair the headset once from Caelestia's Bluetooth menu or `bluetoothctl` first.

## Install

```sh
git clone https://github.com/geo2x/caelestia-pods
cd caelestia-pods
./install.sh
```

Don't use sudo. The installer copies the daemon to `~/.local/share/caelestia-pods` and the card to
`~/.config/quickshell/caelestia-pods`, then enables two systemd user services. Your Caelestia and
Hyprland configs stay as they are.

## Usage

The card appears on its own. From a terminal:

```sh
pods                 # battery and noise mode
pods noise anc       # off, transparency, adaptive, anc
pods cycle
pods connect
pods disconnect
```

If you want a key for the card anyway, add this to `~/.config/caelestia/hypr-user.lua`:

```lua
hl.bind("SUPER + B", hl.dsp.exec_cmd("qs -c caelestia-pods ipc call pods popup"))
```

## Uninstall

```sh
./uninstall.sh
```

## How it works

`caelestia-podsd` talks to the headset over L2CAP (PSM `0x1001`) with Apple's accessory protocol,
and reads the proximity advert the case broadcasts while its lid is open. It serves the state as
JSON lines on a Unix socket in `$XDG_RUNTIME_DIR/caelestia-pods`. The card is its own Quickshell
config reading that socket, so the Caelestia shell itself is never patched.

Nothing in it uses the network. The daemon's unit allows `AF_UNIX` and `AF_BLUETOOTH` sockets and
nothing else, the card runs in an empty network namespace, and the socket only accepts your own
user. Ubuntu 24.04 blocks the user namespaces those units rely on; there the installer drops the
namespace options and keeps the socket filter.

Tests: `python3 -m unittest discover -s tests`

## Credits

Protocol details come from [LibrePods](https://github.com/librepods-org/librepods) and
[WPods](https://github.com/FPNDev/wpods). This is an independent project, not affiliated with
Apple, Beats or Caelestia.
