# Chispas del derrape

Mientras no haya texturas, las chispas se dibujan con un shader (`shared/spark.gdshader`). Para usar arte propio
no hace falta tocar código.

## Poner texturas

1. Copia las imágenes en esta carpeta.
2. Abre `drift_sparks.tscn` y selecciona **DriftSparks**.
3. En **Art**, arrastra las imágenes a **Level Textures**:
   - **Una imagen:** se usa en todos los niveles.
   - **Cinco imágenes:** una por nivel, del 0 al 4 y en ese orden.
   - **Ninguna:** vuelven las del shader.

## Cómo dibujarlas

- PNG con fondo transparente. 128 x 256 px alcanza, porque se ven pequeñas y pasan rápido.
- **Verticales:** la parte de arriba apunta hacia donde vuela la chispa.
- **En blanco o gris claro:** el juego las pinta con el color del nivel. Si ya traen su propio color, desactiva **Tint Textures**.

## Ajustes

| Qué | Dónde |
|---|---|
| Tamaño | **Textured Mesh > Size** |
| Que brillen y se sumen entre sí | **Textured Mesh > Material > Transparency > Blend Mode: Add** |
| Cantidad por nivel | **Level Amounts** |
| Velocidad, apertura y gravedad | **Process Material** de `RearLeft` (las dos ruedas lo comparten) |

Los colores de los niveles están en `common/car/drift_palette.gd` y también los usa el anillo del HUD.
