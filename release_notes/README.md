# Windows version

`README.txt` is the note friends get with the game.

## How to build it again

1. Put `windows_release_x86_64.exe` in `build/tools/`. It comes inside
   `Godot_v4.7-stable_export_templates.tpz`, on the Godot 4.7 download page.
   Git ignores the `build/` folder, so a new computer needs this step again.
2. Export with the **standard Godot 4.7, not the .NET one**: Project > Export > Windows > Export Project,
   without "Export With Debug".
3. Zip the `.exe`, `README.txt` and the Godot license (`Engine.get_license_text()`).

The exported version starts on the curved track. In the editor, F5 still opens the plane.
