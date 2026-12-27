# Graphics asset credits

The first-zone PBR surface pass uses these two Poly Haven materials:

- [Floor Tiles 08](https://polyhaven.com/a/floor_tiles_08) — diffuse and roughness maps, 1K.
- [Concrete Wall 001](https://polyhaven.com/a/concrete_wall_001) — diffuse and roughness maps, 1K.

Both assets are published under the CC0 license. The game applies them with world-space triplanar projection because the procedural architectural meshes do not all contain UV coordinates.

The Android workflow downloads these files using `scripts/fetch_visual_assets.sh` before Godot imports and exports the project.
