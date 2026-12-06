"""BlueZ over D-Bus (Gio). Keeps a live copy of adapters and devices."""

from gi.repository import Gio, GLib

ADAPTER = "org.bluez.Adapter1"
DEVICE = "org.bluez.Device1"
_OM = "org.freedesktop.DBus.ObjectManager"
_PROPS = "org.freedesktop.DBus.Properties"


class BlueZ:
    def __init__(self, on_change):
        self.on_change = on_change
        self.objects = {}
        self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        for iface, sig, cb in ((_OM, "InterfacesAdded", self._added),
                               (_OM, "InterfacesRemoved", self._removed),
                               (_PROPS, "PropertiesChanged", self._props)):
            self.bus.signal_subscribe("org.bluez", iface, sig, None, None,
                                      Gio.DBusSignalFlags.NONE, cb)
        try:
            res = self.bus.call_sync("org.bluez", "/", _OM, "GetManagedObjects", None,
                                     None, Gio.DBusCallFlags.NONE, 5000, None)
            self.objects = {p: dict(i) for p, i in res.unpack()[0].items()}
        except GLib.Error:
            pass  # bluetoothd not up yet; InterfacesAdded will fill this in

    def _added(self, *a):
        path, ifaces = a[5].unpack()
        self.objects.setdefault(path, {}).update(ifaces)
        self.on_change(path, ())

    def _removed(self, *a):
        path, ifaces = a[5].unpack()
        entry = self.objects.get(path, {})
        for i in ifaces:
            entry.pop(i, None)
        if not entry:
            self.objects.pop(path, None)
        self.on_change(path, ())

    def _props(self, _c, _s, path, _i, _n, params):
        iface, changed, gone = params.unpack()
        props = self.objects.get(path, {}).get(iface)
        if props is None:
            return
        props.update(changed)
        for k in gone:
            props.pop(k, None)
        self.on_change(path, changed.keys())

    def adapter(self):
        for path, ifaces in self.objects.items():
            if ADAPTER in ifaces:
                return path, ifaces[ADAPTER]
        return None, {}

    def devices(self):
        return [(p, i[DEVICE]) for p, i in self.objects.items() if DEVICE in i]

    def call(self, path, iface, method, args=None):
        self.bus.call("org.bluez", path, iface, method, args, None,
                      Gio.DBusCallFlags.NONE, 30000, None, None)

    def scan(self, on):
        path, _ = self.adapter()
        if not path:
            return
        if on:
            self.call(path, ADAPTER, "SetDiscoveryFilter", GLib.Variant("(a{sv})", ({
                "Transport": GLib.Variant("s", "le"),
                "DuplicateData": GLib.Variant("b", True)},)))
            self.call(path, ADAPTER, "StartDiscovery")
        else:
            self.call(path, ADAPTER, "StopDiscovery")
