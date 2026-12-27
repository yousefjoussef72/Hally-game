#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fetch() {
  local url="$1"
  local output="$2"
  mkdir -p "$(dirname "$output")"
  if [[ -s "$output" ]]; then
    echo "Keeping existing asset: $output"
    return
  fi
  echo "Downloading $output"
  curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 "$url" --output "$output"
  test -s "$output"
}

fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/floor_tiles_08/floor_tiles_08_diff_1k.jpg" \
  "assets/textures/floor_tiles_08/floor_tiles_08_diff_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/floor_tiles_08/floor_tiles_08_rough_1k.jpg" \
  "assets/textures/floor_tiles_08/floor_tiles_08_rough_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/concrete_wall_001/concrete_wall_001_diff_1k.jpg" \
  "assets/textures/concrete_wall_001/concrete_wall_001_diff_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/concrete_wall_001/concrete_wall_001_rough_1k.jpg" \
  "assets/textures/concrete_wall_001/concrete_wall_001_rough_1k.jpg"

# Yellow Complex: worn carpet.
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/dirty_carpet/dirty_carpet_diff_1k.jpg" \
  "assets/textures/dirty_carpet/dirty_carpet_diff_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/dirty_carpet/dirty_carpet_rough_1k.jpg" \
  "assets/textures/dirty_carpet/dirty_carpet_rough_1k.jpg"

# Dead Mall: terrazzo floor tiles.
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/terrazzo_tiles/terrazzo_tiles_diff_1k.jpg" \
  "assets/textures/terrazzo_tiles/terrazzo_tiles_diff_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/terrazzo_tiles/terrazzo_tiles_rough_1k.jpg" \
  "assets/textures/terrazzo_tiles/terrazzo_tiles_rough_1k.jpg"

# Endless Hotel: worn wooden planks.
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/wood_floor_worn/wood_floor_worn_diff_1k.jpg" \
  "assets/textures/wood_floor_worn/wood_floor_worn_diff_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/wood_floor_worn/wood_floor_worn_rough_1k.jpg" \
  "assets/textures/wood_floor_worn/wood_floor_worn_rough_1k.jpg"

# Forgotten School and Arrival Terminal: worn concrete floors.
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/concrete_floor/concrete_floor_diff_1k.jpg" \
  "assets/textures/concrete_floor/concrete_floor_diff_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/concrete_floor/concrete_floor_rough_1k.jpg" \
  "assets/textures/concrete_floor/concrete_floor_rough_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/concrete_floor_02/concrete_floor_02_diff_1k.jpg" \
  "assets/textures/concrete_floor_02/concrete_floor_02_diff_1k.jpg"
fetch "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/concrete_floor_02/concrete_floor_02_rough_1k.jpg" \
  "assets/textures/concrete_floor_02/concrete_floor_02_rough_1k.jpg"
