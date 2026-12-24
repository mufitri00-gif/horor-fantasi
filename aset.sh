#!/usr/bin/env bash
# Mengunduh aset CC0 dari Poly Haven (salinan di github.com/zuujis-cc0), versi dikunci.
set -euo pipefail
export GIT_TERMINAL_PROMPT=0
mkdir -p aset/m aset/t
tmp=$(mktemp -d)

repo() { # nama commit
  git init -q "$tmp/$1"
  git -C "$tmp/$1" remote add origin "https://github.com/zuujis-cc0/polyhaven-$1.git"
  git -C "$tmp/$1" fetch -q --depth 1 --filter=blob:none origin "$2"
}
models() { # repo model...
  local r=$1; shift
  local paths=()
  for m in "$@"; do paths+=("$m/1k"); done
  git -C "$tmp/$r" checkout -q FETCH_HEAD -- "${paths[@]}"
  for m in "$@"; do mkdir -p "aset/m/$m"; cp -r "$tmp/$r/$m/1k/." "aset/m/$m/"; done
}
tex() { # repo nama_tekstur nama_di_game
  git -C "$tmp/$1" checkout -q FETCH_HEAD -- "$2/1k/$2_diff_1k.jpg" "$2/1k/$2_nor_gl_1k.jpg"
  cp "$tmp/$1/$2/1k/$2_diff_1k.jpg" "aset/t/$3.jpg"
  cp "$tmp/$1/$2/1k/$2_nor_gl_1k.jpg" "aset/t/$3_n.jpg"
}

repo models-nature 5ee24cbc9ecffd4b83c6ef56191fc839acadd397
models models-nature dead_tree_trunk dead_tree_trunk_02 boulder_01 fern_02 dry_branches_medium_01
repo models-architecture 06c6a289e147bc3990d1ef1138adf62ffcffb968
models models-architecture large_castle_door large_iron_gate stone_fire_pit
repo models-furniture fd6b632966e74fc85721a912077fdd70d070fc04
models models-furniture GothicCabinet_01 GothicBed_01 WoodenTable_01 WoodenChair_01 wooden_bookshelf_worn
repo models-lighting 716e50ce0bccf3f965b20b50873c5704b70fde30
models models-lighting Chandelier_02 lantern_chandelier_01 Lantern_01
repo models-containers-and-storage d89e0a55fbf5f46f4991ac72221ac9cef963e1aa
models models-containers-and-storage treasure_chest wine_barrel_01 wooden_crate_02
repo models-weapons 77c53044515ea1a10c8d2749671a3f35d82d214a
models models-weapons kite_shield antique_estoc

repo textures-stone-2 58b6d0dc907e4e5f137801a59c2a12709a56b99d
tex textures-stone-2 medieval_wall_02 wall
tex textures-stone-2 monastery_stone_floor floor
tex textures-stone-2 grey_stone_path path
repo textures-ground-and-terrain-2 55bd14aa239c929c780783d4d0209498db53572c
tex textures-ground-and-terrain-2 forest_leaves_03 ground
repo textures-wood f05c7edfe1f7c7a88ede052ad82093f87498b760
tex textures-wood dark_wooden_planks wood
tex textures-wood bark_brown_02 bark

rm -rf "$tmp"
echo "Aset siap: $(du -sh aset | cut -f1)"
