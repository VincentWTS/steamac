# Focused Control-arrow capture

This patch is based on v1.9.15. It routes Control + Left/Right/Up/Down to the VM
without changing macOS Spaces, Mission Control, or App Exposé shortcut settings.

An active Core Graphics HID event tap captures the keys only when the VM is
the active key window, with no attached sheet, modal window, or tracked native
menu. Other apps retain macOS shortcuts. Control with Command, Option, or Shift
is not captured, except to finish an already-captured arrow press. Control
modifier events use the same path to preserve delivery order.

Grant the custom launcher both Accessibility and Input Monitoring permission in
System Settings → Privacy & Security. Without both permissions, capture remains
unavailable and system shortcuts remain unchanged. Restart FX after granting them.
A locally re-signed build may require removing and re-adding FX in both lists.

The non-diagnostic build does not log individual key events or enumerate system
event taps. It retains only startup and failure messages. Focus loss, menus, and
tap timeouts release captured keys. Its run-loop source and event tap are disposed
with their owner.

Physical keyboard testing confirmed that refreshing Input Monitoring restored the
missing key-down/key-up events and that Ctrl-arrow worked in the guest without
switching macOS Spaces. Application-directed synthetic events are not sufficient
to verify this behavior.

## Tests

On macOS, run `host/launcher/smoke/control-arrows/run.sh`.

The tests cover all four arrows, repeat, modifier-release ordering, modifier
exclusions, Control routing, focus loss, menus, timeout, and delivery failure.
They exercise filtering logic without installing a live event tap.

After building and granting permission, a real-machine check is required:

1. Enable macOS Control-arrow shortcuts.
2. In the VM, confirm the game receives the keys without switching Spaces.
3. Hold an arrow, switch apps, and check for stuck guest keys.
4. In another app, confirm Control-arrow still performs the macOS action.
5. Check native menus, sheets, and FX settings retain normal keyboard behavior.

Use the normal launcher build process. Back up the original app before installing
a custom build. Official app updates can replace this patch.
