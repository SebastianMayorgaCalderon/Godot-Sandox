# Guía de ajustes

Los números que cambian cómo se siente el juego están en un solo archivo: [`game_settings.tres`](game_settings.tres).

## Cambiar algo

1. Abre `game_settings.tres` con doble clic en Godot. Los valores salen en el Inspector, por grupos.
   Deja el cursor sobre un nombre para leer qué hace.
2. Cambia el valor y guarda con el icono de disquete del Inspector.
3. Con el juego abierto, presiona **T**. No hace falta cerrarlo. Arriba sale la hora en que se leyó el archivo.

También puedes editarlo como texto, o pedírselo a Claude: *"en el archivo de variables, sube el tiempo del combo a 0.8"*.

Si un valor es imposible, el auto se queda quieto y la pantalla dice cuál corregir.

## Qué tocar según lo que quieras sentir

| Quiero que... | Variable | Hacia dónde |
|---|---|---|
| El anillo y los multiplicadores se llenen más rápido | `drift_level_times` | Bajar |
| Haya más tiempo entre derrapes sin perder el combo | `redrift_time` | Subir |
| Derrapar dé más velocidad | `drift_level_gains` | Subir |
| Sea más fácil empezar un derrape | `drift_min_turn`, `drift_min_speed` | Bajar |
| El auto se cruce más | `drift_max_angle` | Subir |
| El auto se cruce más rápido | `drift_open_speed`, `drift_kick` | Subir |
| Las curvas derrapando sean más cerradas | `drift_turn` | Subir |
| Tenga más control de la curva con la dirección | `drift_steer_share` | Subir |
| Los derrapes en recta duren más antes de salirse | `drift_widest_turn` | Bajar |
| El auto se enderece más lento al soltar | `drift_recovery_time` | Subir |
| Vaya más rápido sin derrapar | `max_speed`, `acceleration` | Subir |
| Derrapar importe más que agarrar | `grip` | Bajar |
| El auto se sienta más pesado | `turn_buildup`, `turn_settle` | Bajar |
| La velocidad ganada se pierda al terminar el combo | `keep_extra_speed` | Apagar |
| Los giros sean más rápidos | `spin_rate` | Subir |
| Haya más puntos | `points_per_second`, `level_multipliers` | Subir |
| Los checkpoints importen más | `points_per_checkpoint` | Subir |
| Los puntos se queden más tiempo junto al auto | `points_wait_times` | Subir |
| Los choques perdonen más | `crash_angle` | Subir |

Las listas van en orden de nivel. `drift_level_times` tiene cuatro valores: X2, X3, X9 y X20.
Las demás tienen cinco, porque el primero es antes de X2.

**Cambia una o dos cosas a la vez.** Con más, no se sabe cuál hizo la diferencia.

## Probar versiones distintas

Cada idea va en su propia branch, que solo cambia `game_settings.tres`:

1. Crea la branch desde la principal, con un nombre como `ajustes/combo-largo`.
2. Cambia los valores y también `version_name`. Ese nombre sale arriba en la pantalla, para saber cuál estás jugando.
3. Haz el commit antes de cambiar de branch, para no perder los valores.
4. Al cambiar de branch con el juego abierto, presiona **T**.

O pídeselo a Claude: *"haz una versión con el combo más largo"*.

Para ver en qué se diferencian dos versiones:

```
git diff ajustes/combo-largo ajustes/derrape-rapido -- game_settings.tres
```

La que más te guste se une a la branch principal.

## Agregar una variable nueva

1. Agrégala en `common/settings/game_settings.gd`, con su unidad y una línea que diga qué se siente al cambiarla. Sin valor.
2. Pon su valor en `game_settings.tres` y en `tests/rules_settings.tres`.
3. Úsala con `settings.nombre`. No la copies a otro lado.

Las pruebas usan `tests/rules_settings.tres`, que tiene valores fijos, así que ajustar el juego no las rompe.
Dos usan el archivo real: `test_settings.gd` revisa que sus valores sean posibles, y `test_race.gd` avisa si
con ellos derrapar ya no es más rápido que ir recto.
