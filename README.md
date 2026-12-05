# Voices of Carpathians (VoC)
**Godot 4.7 | Sci-Fi Survival Horror / Immersive Sim**

---

## 🎮 Current State: Vertical Slice Prototype

This is the initial prototype structure for the vertical slice. The following systems are implemented:

### ✅ Core Systems (P0)
- **EventBus** — Global signal bus for decoupled communication
- **GameManager** — Game state, time, towers, progression, save slots, flags system
- **SaveSystem** — JSON-based save/load with multiple slots, versioning, auto-save
- **Localization** — CSV-based with TranslationServer, runtime language switching (EN/UK ready)
- **DialogueSystem** — Witcher 3/Skyrim style short dialogues with choices & consequences
- **PlayerController** — FPS movement (walk/sprint/crouch/jump), head bob, lean, stamina, interaction raycast
- **PlayerStats** — Resource with Health, Hunger, Thirst, Sleep, Stress, Sanity + drain rates
- **TerminalSystem** — World-space CLI with commands: `help`, `stats`, `scan`, `time`, `status`, `order`, `repair`, `logs`, `travel`, `clear`, `version`, `dialogue`
- **TimeOfDay** — Dynamic lighting, sky, fog, volumetric based on game hour

### ✅ World Systems (P1)
- **TowerNode** — Interactable towers with repairable modules (power, antenna, sensor)
- **AnomalyZone** — Area3D zones applying stress/damage/effects based on type
- **ItemPickup** — Physical items in world with bobbing animation, pickup interaction

### 📁 Project Structure
```
vo-c/
├── _Scenes/           # MainMenu, Base, DialogueUI
├── _Scripts/
│   ├── Core/          # EventBus, GameManager, SaveSystem, Localization, DialogueSystem
│   ├── Player/        # PlayerController, PlayerStats
│   ├── UI/            # TerminalSystem, MainMenu
│   ├── World/         # TowerNode, AnomalyZone, ItemPickup
│   └── Systems/       # TimeOfDay
├── _Art/
│   ├── _Models/       # (empty - using CSG/primitives)
│   ├── _Materials/    # CRTShader for terminal
│   ├── _Prefabs/      # Terminal, TowerNode, ItemPickup, AnomalyZone
│   └── _Textures/     # (empty)
├── _Audio/            # Ambient, SFX, Music, Voice folders
├── _UI/               # Fonts, Icons folders
└── _Data/
    ├── Items/         # ItemData.gd + factory methods
    ├── Recipes/       # CraftingRecipe.tres (to create)
    ├── Events/        # RandomEvent.tres (to create)
    ├── Towers/        # TowerConfig.tres (to create)
    ├── Localization/  # en.csv, uk.csv (future)
    └── Dialogues/     # .tres dialogue resources
```

---

## 🚀 Quick Start

### 1. Open in Godot 4.7
- Open Godot 4.7 (or 4.7.x)
- Import project: Select `project.godot` in `D:\Godot Project\vo-c`

### 2. Add Required Font
The terminal uses **JetBrains Mono** (monospace). Download and place at:
```
_UI/Fonts/JetBrainsMono-Regular.ttf
```
Or change the font reference in `Terminal.tscn` to a system font.

**Download:** https://github.com/JetBrains/JetBrainsMono/releases

### 3. Run the Project
- Press **F5** (Play) or click Play button
- Main menu loads → Click **NEW GAME**
- You spawn at the base building

### 4. Test Controls
| Action | Key |
|--------|-----|
| Move | WASD |
| Sprint | LShift |
| Crouch | LCtrl |
| Jump | Space |
| Interact | E |
| Terminal | T |
| Flashlight | F |
| Inventory | Tab |
| Pause | Esc |
| Quick Save | F5 |
| Quick Load | F9 |

### 5. Terminal Commands
Walk to the terminal (green screen on table), press **T**:
```
help                    - Show all commands
stats                   - Player vitals
scan                    - Scan area
time                    - Current game time
status                  - Tower status
order ration            - Order supplies (5-15 min delivery)
repair tower_alpha power - Repair tower module
logs                    - System logs
travel base             - Fast travel (not implemented)
clear                   - Clear terminal
dialogue intro_contact  - Test dialogue system
```

---

## 🎯 Next Development Steps (Priority Order)

### Week 1: Core Loop Completion
1. **Inventory UI** — Grid-based inventory with drag/drop, weight limit
2. **Crafting System** — Recipes from `_Data/Recipes/`, workbench interaction
3. **Tower Repair QTE** — Mini-game at tower (progress bar + timing)
4. **RandomEventManager** — Audio cues → TRACE/MATERIALIZED/GHOST outcomes
5. **NightmareManager** — Scene transition to nightmare scenes

### Week 2: Polish & Atmosphere
1. **HUD** — Health/Hunger/Thirst/Sleep/Stress bars + compass + anomaly direction
2. **Post-Processing** — Volumetric fog, color grading, vignette, film grain, chromatic aberration
3. **Audio System** — Ambient layers, dynamic music, 3D positional audio
4. **Save/Load Integration** — Auto-save on sleep, base exit, tower repair

### Week 3: Content & Narrative
1. **Data Disks** — Physical items unlocking terminal commands/lore
2. **Dialogue System** — Simple Resource-based dialogue for terminal messages
3. **First Narrative Beat** — Prologue → Day 1-3 progression
4. **Anomaly Types** — Spatial, Temporal, Psychic, Radiation with unique shaders

---

## 🔧 Adding Assets

### Fonts
Place `.ttf`/`.otf` in `_UI/Fonts/` and update references in `.tscn` files.

### Models
Export `.glb`/.`gltf` to `_Art/_Models/`, create scenes in `_Art/_Prefabs/`.

### Audio
- Ambient loops: `_Audio/Ambient/` (ogg, looped)
- SFX: `_Audio/SFX/` (ogg, short)
- Music: `_Audio/Music/` (ogg, 1-3 min loops)
- Voice: `_Audio/Voice/` (ogg, dialogue)

### Shaders
Add `.gdshader` files to `_Art/_Materials/`, assign to `ShaderMaterial`.

---

## 📝 Development Notes

### Architecture Decisions
- **Autoloads** for global systems (EventBus, GameManager, SaveSystem)
- **Resources** (.tres) for all data: Items, Recipes, Stats, TimeOfDay
- **Signals/EventBus** for decoupled communication
- **CSG/Primitives** for blockout — replace with low-poly models later
- **World-space UI** for terminal (CanvasLayer on MeshInstance3D)

### Performance Targets
- 60 FPS @ 1080p on GTX 1060 / RX 580 class
- Forward+ renderer with volumetric fog
- Jolt Physics for future vehicle/ragdoll

### Git Workflow
```bash
cd D:\Godot Project\vo-c
git init
git add .
git commit -m "Initial vertical slice structure"
# Add remote and push
```

---

## 📚 References & Inspiration
- **Signalis** — Terminal UI, psychological horror, resource management
- **S.T.A.L.K.E.R.** — Anomalies, artifacts, faction reputation, atmosphere
- **Voices of the Void** — Terminal commands, drone delivery, signal scanning
- **Pacific Drive** — Repair mechanics, anomaly zones, car as base
- **Green Hell** — Survival stats, sanity, crafting

---

## 🐛 Known Issues / TODOs
- [ ] Font not included (download JetBrains Mono)
- [ ] No audio files (placeholders only)
- [ ] Inventory UI not implemented
- [ ] Crafting UI not implemented
- [ ] Tower repair QTE not implemented
- [ ] RandomEventManager not implemented
- [ ] Nightmare scenes not created
- [ ] Main menu "Continue" needs save detection
- [ ] No post-processing setup in Base.tscn
- [ ] TimeOfDay not bound to Base scene Environment
- [ ] AnomalyZone test uses ItemPickup prefab (fix in Base.tscn)

---

## 📄 License
Proprietary — All rights reserved. Internal prototype only.

---

*Last updated: 2026-12-05 | Godot 4.7 | Vertical Slice v0.1.0-alpha*