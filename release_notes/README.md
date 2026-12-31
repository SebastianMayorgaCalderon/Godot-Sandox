# Versión de Windows

`LEEME.txt` es la nota que reciben los amigos junto al juego.

## Cómo volver a crearla

1. Pon `windows_release_x86_64.exe` en `build/tools/`. Viene dentro de
   `Godot_v4.7-stable_export_templates.tpz`, en la página de descargas de Godot 4.7.
   Git ignora la carpeta `build/`, así que en una computadora nueva hay que repetir este paso.
2. Exporta con Godot 4.7 **normal, no el de .NET**: Project > Export > Windows > Export Project,
   sin "Export With Debug".
3. Comprime en un zip el `.exe`, `LEEME.txt` y la licencia de Godot (`Engine.get_license_text()`).

La versión exportada empieza en la pista con curvas; en el editor, F5 sigue abriendo el plano.
