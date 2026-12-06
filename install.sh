#!/usr/bin/env bash
# Install caelestia-pods for the current user. Arch and Debian/Ubuntu. No root.
set -euo pipefail

repo="$(cd "$(dirname "$0")" && pwd)"
share="$HOME/.local/share/caelestia-pods"
bin="$HOME/.local/bin"
qsdir="$HOME/.config/quickshell/caelestia-pods"
units="$HOME/.config/systemd/user"

say() { printf ':: %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "run this as your normal user, not root"

# shellcheck disable=SC1091
. /etc/os-release
case " ${ID:-} ${ID_LIKE:-} " in
    *" arch "*) deps="sudo pacman -S --needed python-gobject bluez bluez-utils" ;;
    *" debian "* | *" ubuntu "*) deps="sudo apt install python3-gi bluez" ;;
    *) deps="install PyGObject and BlueZ with your package manager" ;;
esac

python3 -I -c 'import socket; socket.AF_BLUETOOTH' 2>/dev/null \
    || die "python3 has no Bluetooth socket support"
python3 -I -c 'import gi; gi.require_version("Gio", "2.0")' 2>/dev/null \
    || die "PyGObject is missing: $deps"
command -v bluetoothctl >/dev/null || die "BlueZ is missing: $deps"
qs="$(command -v qs || command -v quickshell || true)"
[[ -n $qs ]] || die "Quickshell (qs) not found. Install Caelestia first."

qml_found=
for dir in /usr/lib/qt6/qml /usr/lib/*-linux-gnu/qt6/qml /usr/local/lib/qt6/qml /usr/local/lib/*-linux-gnu/qt6/qml; do
    [[ -d $dir/Caelestia/Config ]] && qml_found=1
done
[[ -n $qml_found ]] || die "Caelestia shell not found (no Caelestia.Config QML module)"

busctl --system call org.bluez / org.freedesktop.DBus.ObjectManager GetManagedObjects >/dev/null 2>&1 \
    || die "can't reach BlueZ over D-Bus. Is bluetooth.service running? On Debian you may need: sudo usermod -aG bluetooth $USER"

say "installing daemon to $share"
mkdir -p "$share" "$bin" "$units"
rm -rf "$share/podsd"
cp -r "$repo/podsd" "$share/podsd"
find "$share/podsd" -name '__pycache__' -prune -exec rm -rf {} +
install -m 0755 "$repo/bin/caelestia-podsd" "$repo/bin/pods" "$bin/"

say "installing card to $qsdir"
rm -rf "$qsdir"
mkdir -p "$qsdir"
cp -r "$repo/quickshell/caelestia-pods/." "$qsdir/"

say "installing systemd user units"
install -m 0644 "$repo/systemd/caelestia-podsd.service" "$units/"
sed "s|/usr/bin/qs|$qs|" "$repo/systemd/caelestia-pods-ui.service" >"$units/caelestia-pods-ui.service"

# Namespace sandboxing needs unprivileged user namespaces. Ubuntu 24.04 and some
# hardened kernels block them. Fall back to the seccomp-only sandbox there; the
# address family filter (no IP sockets) applies either way.
for unit in caelestia-podsd caelestia-pods-ui; do rm -rf "$units/$unit.service.d"; done
if [[ ${CAELESTIA_PODS_NO_USERNS:-} == 1 ]] \
    || ! systemd-run --user --wait -q -p PrivateUsers=yes -p PrivateNetwork=yes /bin/true 2>/dev/null; then
    say "user namespaces unavailable: using the seccomp-only sandbox"
    for unit in caelestia-podsd caelestia-pods-ui; do
        mkdir -p "$units/$unit.service.d"
        install -m 0644 "$repo/systemd/no-userns.conf" "$units/$unit.service.d/"
    done
fi

systemctl --user daemon-reload
systemctl --user enable caelestia-podsd.service caelestia-pods-ui.service
systemctl --user restart caelestia-podsd.service caelestia-pods-ui.service

say "done. Open the case near this machine and the card comes up."
