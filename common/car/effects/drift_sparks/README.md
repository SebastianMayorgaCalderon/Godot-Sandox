# Drift sparks

Until there are textures, a shader draws the sparks (`shared/spark.gdshader`). Using your own art needs no code.

## Adding textures

1. Copy the images into this folder.
2. Open `drift_sparks.tscn` and select **DriftSparks**.
3. In **Art**, drag the images to **Level Textures**:
   - **One image:** used on every level.
   - **Five images:** one per level, from 0 to 4 and in that order.
   - **None:** the shader sparks come back.

## How to draw them

- PNG with a transparent background. 128 x 256 px is enough, because they look small and go by fast.
- **Vertical:** the top points to where the spark flies.
- **White or light gray:** the game paints them with the color of the level. If they already have their own color, turn off **Tint Textures**.

## Settings

| What | Where |
|---|---|
| Size | **Textured Mesh > Size** |
| Make them glow and add up | **Textured Mesh > Material > Transparency > Blend Mode: Add** |
| Amount on each level | **Level Amounts** |
| Speed, spread and gravity | **Process Material** of `RearLeft` (both wheels share it) |

The level colors are in `common/car/drift_palette.gd`. The ring of the HUD uses them too.
