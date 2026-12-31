# Sonidos del carro

## Origen y licencia

Todo archivo de sonido del proyecto debe estar en esta tabla. Una prueba lo revisa.

| Archivo | Qué es | Origen | Licencia |
|---|---|---|---|
| `engine_low.wav` | Motor a baja velocidad | `make_sounds.gd` | Propio |
| `engine_high.wav` | Motor a alta velocidad | `make_sounds.gd` | Propio |
| `wind.wav` | Viento | `make_sounds.gd` | Propio |
| `tires.wav` | Llantas al derrapar | `make_sounds.gd` | Propio |
| `level_up.wav` | Subir de nivel | `make_sounds.gd` | Propio |
| `release.wav` | Soltar el derrape | `make_sounds.gd` | Propio |
| `wall_hit.wav` | Choque contra un muro | `make_sounds.gd` | Propio |
| `checkpoint.wav` | Cruzar un checkpoint | `make_sounds.gd` | Propio |

## Cambiar el volumen

Abre `car_sound.tscn`, selecciona un sonido y cambia **Volume dB**. Ese es su volumen máximo.

## Usar otro sonido

1. Copia el archivo en esta carpeta y agrégalo a la tabla con su origen y su licencia. Debe permitir vender el juego.
2. Arrástralo a **Stream** en su nodo de `car_sound.tscn`.
3. El motor, el viento y las llantas se repiten sin parar: en la pestaña **Importar**, pon **Loop Mode** en **Forward** y reimporta.

Los dos sonidos del motor deben tener la misma nota, porque uno se mezcla con el otro.

`make_sounds.gd` crea los sonidos propios. Al ejecutarlo se reemplazan esos ocho archivos.
