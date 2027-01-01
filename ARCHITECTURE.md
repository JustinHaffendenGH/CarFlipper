# Car Flipper Prototype — Project Architecture

This repository follows a feature-based Godot 4.8 studio layout under `src/`. Binary asset folders (`models/`, `textures/`, `sprites/`, `sounds/`, `blender_sources/`) remain at the repository root to preserve `.import` caches and Blender export paths.

## Directory Layout

```text
src/
├── autoload/
│   └── global.gd                 # Live game state, economy, save/load, time/day progression, offer handling
├── core/
│   ├── scene_paths.gd            # ScenePaths: single source of truth for scene res:// paths
│   ├── game_catalogs.gd          # GameCatalogs: trends, upgrades, locations, car templates, part/fluid pools
│   ├── mot_service.gd            # MOTService: MOT state normalization, failure sync, and test evaluation
│   ├── engine_synth.gd           # EngineSynth: vehicle-specific procedural engine audio synthesis
│   ├── ui_theme.gd               # UITheme: shared workshop dark palette and styled card/button builders
│   └── procedural_sfx.gd         # ProceduralSfx: runtime WAV synthesis for workshop and minigame SFX
└── features/
    ├── main_menu/                # Title screen and 3D showroom backdrop
    ├── garage_hub/               # Hub navigation, bay upgrades, workshop tool upgrades, reputation
    ├── workshop/
    │   ├── main.tscn / main.gd   # Workshop controller, fluid/detailing/repair orchestration
    │   ├── workshop_3d.gd        # 3D bay viewport, articulated 2-post lift, hood, decals, camera
    │   ├── workshop_catalog.gd   # WorkshopCatalog: model paths, jack points, paints, wheels, part zones
    │   ├── workshop_mesh_utils.gd# WorkshopMeshUtils: mesh traversal, surface extraction, triangle raycast
    │   └── workshop_textures.gd  # WorkshopTextures: procedural monitor screen texture
    ├── marketplace/              # Listings, inspection, bidding, photo capture service, listing cards
    ├── inventory/                # Owned parts, active AutoTrader listings, offer counter/accept/delist
    ├── past_projects/            # Completed flips history with before/after snapshots
    ├── debug/                    # Sandbox/debug launcher for testing cars and minigames
    └── minigames/
        ├── minigame_assets.gd    # MinigameAssets: shared texture fallback loader
        ├── shipping_box_builder.gd # ShippingBoxBuilder: procedural cardboard/label textures & box panels
        ├── dpf_config.gd         # DPFConfig: DPF torque, thermal, and bolt-order constants
        └── *_minigame.gd         # Individual repair minigames (brake, clutch, diagnostic, dpf, exhaust, fluid, ignition, install, timing_chain)
```

## Key Conventions

- **Autoload:** `Global` is registered by path (`res://src/autoload/global.gd`) in `project.godot` so fresh checkouts load reliably even before `.godot/uid_cache.bin` is generated.
- **Scene transitions:** Use `ScenePaths.*` constants instead of hardcoded `res://.../*.tscn` strings.
- **Pure logic & catalogs:** Static configuration tables, geometry math, and procedural asset builders live in `RefCounted` classes with `class_name` so they can be reused and tested independently.
- **UID safety:** Always move `.gd`/`.tscn` files together with their `.uid` sidecar files.

## Headless Validation

To refresh caches and verify that all scripts and scenes load cleanly in Godot 4.8:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import --quit
```
