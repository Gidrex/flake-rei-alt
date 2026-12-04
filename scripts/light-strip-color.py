"""Print the selected hex color when the user confirms the GTK picker."""

import sys

import gi

gi.require_version("Gdk", "4.0")
gi.require_version("Gtk", "4.0")
from gi.repository import Gdk, GLib, Gtk


def main():
    initial = Gdk.RGBA()
    initial.parse(sys.argv[1])

    chooser = Gtk.ColorChooserWidget()
    chooser.set_property("show-editor", True)
    chooser.set_use_alpha(False)
    chooser.set_rgba(initial)

    window = Gtk.Window(title="Monitor backlight · Enter to apply", resizable=False)
    chooser.set_margin_top(12)
    chooser.set_margin_bottom(12)
    chooser.set_margin_start(12)
    chooser.set_margin_end(12)
    window.set_child(chooser)
    loop = GLib.MainLoop()
    window.connect("close-request", lambda _: loop.quit())

    def apply():
        color = chooser.get_rgba()
        channels = (round(value * 255) for value in (color.red, color.green, color.blue))
        print("#{0:02x}{1:02x}{2:02x}".format(*channels))
        window.close()

    def on_key_press(_controller, keyval, _keycode, _state):
        if keyval == Gdk.KEY_Escape:
            window.close()
        elif keyval in (Gdk.KEY_Return, Gdk.KEY_KP_Enter):
            entry = window.get_focus()
            if isinstance(entry, Gtk.Text):
                entry = entry.get_parent()
            if isinstance(entry, Gtk.Entry):
                # Commit a typed hex value before reading the chooser.
                entry.emit("activate")
            apply()
        else:
            return False
        return True

    keys = Gtk.EventControllerKey()
    keys.set_name("light-strip-confirm")
    keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
    keys.connect("key-pressed", on_key_press)
    window.add_controller(keys)
    window.present()
    loop.run()


if __name__ == "__main__":
    main()
