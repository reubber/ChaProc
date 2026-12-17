# Changelog

## v1.3.1
- The addon list now shows the addon as "ChaProc - Thistle Tea Reminder".
- Clearer addon description.

## v1.3.0
- Support for WoW: Forever 1.60.1 (live) and 1.60.2 (PTR): interface 16001, 16002.
- Uses `C_Item.GetItemInfo` (the global `GetItemInfo` was removed in Forever).
- Opening the options panel is now protected against errors.
- Automatic CurseForge packaging with BigWigsMods/packager.

## v1.2.0
- Clicking the proc icon drinks Thistle Tea (in combat, with a hostile target).
- `/chaproc click on|off`.

## v1.1.0
- The proc stays on screen until energy reaches 28 (`/chaproc hideat`).
- `wide` mode for when energy is secret in combat.

## v1.0.0
- First release: clickable-skill-style proc, PvP below 5 energy, PvE below 5 energy and below 25% health.
