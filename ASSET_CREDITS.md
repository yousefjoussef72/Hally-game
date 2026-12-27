# Graphics asset credits

The first-zone PBR surface pass uses these two Poly Haven materials:

- [Floor Tiles 08](https://polyhaven.com/a/floor_tiles_08) — diffuse and roughness maps, 1K.
- [Concrete Wall 001](https://polyhaven.com/a/concrete_wall_001) — diffuse and roughness maps, 1K.

Both assets are published under the CC0 license. The game applies them with world-space triplanar projection because the procedural architectural meshes do not all contain UV coordinates.

The Android workflow downloads these files using `scripts/fetch_visual_assets.sh` before Godot imports and exports the project.

- [Dirty Carpet](https://polyhaven.com/a/dirty_carpet) — Yellow Complex floor, diffuse and roughness, 1K.
- [Terrazzo Tiles](https://polyhaven.com/a/terrazzo_tiles) — Dead Mall floor, diffuse and roughness, 1K.
- [Wood Floor Worn](https://polyhaven.com/a/wood_floor_worn) — Endless Hotel floor, diffuse and roughness, 1K.
- [Concrete Floor](https://polyhaven.com/a/concrete_floor) — Forgotten School floor, diffuse and roughness, 1K.
- [Concrete Floor 02](https://polyhaven.com/a/concrete_floor_02) — Arrival Terminal floor, diffuse and roughness, 1K.

All of these Poly Haven assets are published under CC0. Each zone uses a different floor material; wall plaster is tinted to preserve the color identity of each environment.
