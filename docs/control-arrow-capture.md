# Focused Control-arrow capture

This patch is based on v1.9.15. It routes Control + Left/Right/Up/Down to the VM
without changing macOS Spaces, Mission Control, or App Exposé shortcut settings.

An active Core Graphics HID event tap captures the keys only when the VM is
the active key window, with no attached sheet, modal window, or tracked native
menu. Other apps retain macOS shortcuts. Control with Command, Option, or Shift
is not captured, except to finish an already-captured arrow press. Control
modifier events use the same path to preserve delivery order.

Grant the custom launcher Accessibility permission in System Settings → Privacy
& Security → Accessibility. Without permission, capture remains unavailable and
system shortcuts remain unchanged. After granting permission, refocus the VM or
restart FX. A locally re-signed build may require a new permission grant.
The tap logs only the first twelve arrow attempts (Control state, focus/menu eligibility,
and whether delivery succeeded), with no general keyboard input recorded.
Startup diagnostics report the actual tap registration, enabled state, and whether
any callback has arrived, without recording general key contents.
HID placement is intended to filter physical input before system shortcut handling;
this must be verified with a physical keyboard, not application-directed test events. Focus loss, menus, and tap timeouts release
captured keys. Its run-loop source and event tap are disposed with their owner.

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
