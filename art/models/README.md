# Drop-In Realistic 3D Models (`art/models/`)

Every character, building, and prop in *Before the Fire* automatically loads a realistic `.glb` / `.gltf` mesh from this folder when present (registered in `data/models.json`). Anything not placed here yet falls back to the built-in placeholder mesh, so you can upgrade one character or building at a time with **zero code changes**.

## Folder layout

```
art/models/
  characters/
    rith.glb
    ta_som.glb
    sambath.glb
    pheap.glb
    mae_srey.glb
    chenda.glb
    virendra.glb
    watchman.glb
    guard.glb
    trader.glb
  buildings/
    gate_house.glb
    stilt_house.glb
    market.glb
    virendra_office.glb
    water_gate.glb
    bridge.glb
  props/
    canoe.glb
    sugar_palm.glb
    banana.glb
    gate_wheel.glb
    measuring_post.glb
    water_desk.glb
    board_table.glb
    mooring_post.glb
```

## Fastest workflow to turn your `art/concepts/` art into realistic `.glb` models

### 1. Realistic characters from your concept sheets
- **Fastest (AI Image-to-3D — ~5 minutes per character):**
  1. Crop the front standing view of `art/concepts/concept_rith.png` (or `concept_virendra.png`, `concept_chenda.png`, `concept_bopha.png`, `concept_kosal.png`).
  2. Upload to **Tripo3D**, **Meshy**, or **Hyper3D Rodin** → generate textured realistic 3D mesh → run Auto-Rig (with `Idle` and `Walk` animations) → export as **GLB**.
  3. Save as `art/models/characters/rith.glb` (feet on Y=0, facing +Z; the loader auto-scales to 1.72 m and auto-detects `Idle` and `Walk` clips).
- **Free local human anatomy (Blender + MPFB2 + Mixamo):**
  1. Generate a realistic Southeast Asian human in Blender with **MPFB2 / MakeHuman**, add draped *sampot* cloth and topknot, export FBX to **Mixamo** (free) for realistic `Idle` and `Walking` mocap clips, merge clips in Blender, and export **glTF 2.0 (.glb)**.

### 2. Realistic buildings & props
- Generate or commission `gate_house.glb`, `stilt_house.glb`, `virendra_office.glb`, `canoe.glb` using `art/concepts/place_canal_rice_fields.png` and `place_river_district.png`, and drop them into `art/models/buildings/` or `art/models/props/`.

### 3. Import into Godot (one command)
After adding any `.glb` or `.png` texture under `art/`, run once:
```powershell
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --import
```
Then launch the game—the realistic model appears immediately.
