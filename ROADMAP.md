# Voices of Carpathians - Development Roadmap

**Last Updated:** 2026-12-05
**Project State:** Core framework stable, Inventory UI implemented

---

## ✅ COMPLETED (Core Framework)

### Architecture & Systems
- [x] **EventBus** - Global signal bus with 40+ signals for decoupled communication
- [x] **GameManager** - Central game state (day cycle, towers, flags, reputation)
- [x] **SaveSystem** - JSON save/load with metadata, multiple slots, versioning
- [x] **Localization** - CSV-based with TranslationServer integration (EN/UK)
- [x] **DialogueSystem** - Witcher 3 style with choices/consequences
- [x] **TimeOfDay** - Dynamic lighting, sky, fog, volumetric based on game hour

### Player Controller
- [x] FPS movement (walk/sprint/crouch/jump)
- [x] Head bob & camera lean (fixed inversion)
- [x] Stamina system with drain/regen
- [x] Interaction raycast (E key)
- [x] Terminal toggle (T key)
- [x] Quick save/load (F5/F9)
- [x] **Inventory system** (NEW - this session)

### World Systems
- [x] **TowerNode** - Interactable towers with 3 modules (power, antenna, sensor)
- [x] **AnomalyZone** - 4 anomaly types with particle effects
- [x] **ItemPickup** - Physics items with bobbing/rotation
- [x] **BaseLevel** - Environment setup, material creation, player spawning

### UI Systems
- [x] **MainMenu** - New game, continue, settings, quit with save detection
- [x] **TerminalSystem** - REPL CLI with 11 commands, CRT glitch effects
- [x] **InventoryUI** - Grid-based with drag&drop, tooltips, context menus (NEW)

### Data & Resources
- [x] **ItemData** - Base resource with factory methods for 15+ items
- [x] **PlayerStats** - 6 vitals + drain rates + stress thresholds
- [x] **Inventory** - Grid-based with weight limit, stacking, sorting
- [x] **ItemDatabase** - Singleton registry for all item definitions
- [x] **Localization CSVs** - 150+ keys (EN/UK)

### Scenes & Prefabs
- [x] MainMenu.tscn, Base.tscn, DialogueUI.tscn
- [x] Terminal.tscn, TowerNode.tscn, AnomalyZone.tscn, ItemPickup.tscn
- [x] InventoryUI.tscn (NEW)
- [x] CRTShader.gdshader with stress-driven glitch

### Fixes Applied
- [x] GDScript 3→4 migration issues across all scripts
- [x] Scene file parsing (removed UIDs, inline resources)
- [x] Player spawn/camera issues
- [x] Inverted camera lean fixed
- [x] "Condition !is_inside_tree()" warning fixed
- [x] Clean headless run with no errors/warnings

---

## 🚧 IN PROGRESS / NEXT UP (Week 1 MVP)

### Inventory & Items
- [ ] **Stack splitting dialog** - UI for splitting item stacks
- [ ] **Item inspection UI** - Detailed view for data disks, lore items
- [ ] **Equipment slots** - Head, body, hands, mask, belt (UI + logic)
- [ ] **Weight warning effects** - Visual/audio feedback when overloaded

### Crafting System
- [ ] **Recipe resource** - Input items, output item, crafting station type
- [ ] **CraftingDatabase** - Registry of all recipes
- [ ] **Workbench interaction** - UI for crafting at base
- [ ] **Field crafting** - Limited recipes without workbench
- [ ] **Disassembly** - Break items into components

### Tower Repair QTE
- [ ] **Repair mini-game** - Timed button presses / hold patterns
- [ ] **Module-specific QTEs** - Different patterns for power/antenna/sensor
- [ ] **Tool requirements** - Specific tools needed per module
- [ ] **Skill checks** - Player stats affect success chance
- [ ] **Repair rewards** - Components, reputation, unlocks

### Random Event Manager
- [ ] **Event resource** - Triggers, conditions, outcomes, rewards
- [ ] **Event spawning** - World events (anomalies, patrols, crashes)
- [ ] **Dynamic difficulty** - Scale with day/progression
- [ ] **Faction interactions** - Corp/Beastfolk/UnAks events

### Nightmare Manager
- [ ] **Nightmare types** - Psychological, physical, environmental
- [ ] **Nightmare phases** - Setup, active, resolution
- [ ] **Sanity mechanics** - Stress/sanity drain during nightmares
- [ ] **Rewards/consequences** - Items, flags, stat changes

---

## 📋 WEEK 2+ PLANNED

### World Expansion
- [ ] Additional levels/areas (Forest, Ruins, Underground)
- [ ] Dynamic weather system
- [ ] Day/night NPC schedules
- [ ] Drone delivery system

### Combat & Stealth
- [ ] Weapon system (melee, ranged, throwables)
- [ ] Enemy AI (patrol, investigate, hunt)
- [ ] Stealth mechanics (noise, visibility, takedowns)
- [ ] Damage system (body parts, bleeding, radiation)

### Narrative Systems
- [ ] Full dialogue integration with radio/terminal contacts
- [ ] Quest/log system
- [ ] Faction reputation consequences
- [ ] Multiple endings

### Polish & Optimization
- [ ] Settings menu (graphics, audio, controls)
- [ ] Save/load UI in main menu
- [ ] Performance optimization
- [ ] Localization expansion (more languages)

---

## 🐛 KNOWN ISSUES / TECH DEBT

### Code Quality
- [ ] InventoryUI: Stack splitting dialog not implemented
- [ ] InventoryUI: Item inspection UI not implemented
- [ ] ItemDatabase: Needs editor plugin for easier item creation
- [ ] SaveSystem: Inventory save/load needs ItemDatabase resolution
- [ ] PlayerStats: Missing consume_food/consume_water methods (use heal/consume_medicine)

### Architecture
- [ ] EventBus: Consider typed signal wrapper for type safety
- [ ] GameManager: Large class - consider splitting into modules
- [ ] Need SceneLoader for async scene transitions with loading screen

### Testing
- [ ] No automated tests
- [ ] Need integration test for save/load cycle
- [ ] Need stress test for inventory with many items

---

## 🎯 IMMEDIATE NEXT STEPS (Priority Order)

1. **Test Inventory UI** - Run project, verify Tab opens inventory, items display, drag&drop works
2. **Implement Stack Split Dialog** - Simple number input popup
3. **Add Equipment Slots UI** - Extend InventoryUI with equipment panel
4. **Create Crafting Recipe System** - Resource + database + workbench UI
5. **Build Tower Repair QTE** - Mini-game scene + integration with TowerNode
6. **Implement RandomEventManager** - Spawn events in BaseLevel
7. **Implement NightmareManager** - Night phase trigger + UI

---

## 📁 KEY FILES TO MODIFY NEXT

| Feature | Files to Create/Modify |
|---------|------------------------|
| Stack Split | `_Scripts/UI/StackSplitDialog.gd`, `_Scenes/StackSplitDialog.tscn` |
| Equipment | `_Scripts/UI/EquipmentUI.gd`, `_Scenes/EquipmentUI.tscn` |
| Crafting | `_Data/Crafting/Recipe.gd`, `_Data/Crafting/CraftingDatabase.gd`, `_Scripts/UI/CraftingUI.gd` |
| Tower Repair QTE | `_Scripts/World/TowerRepairQTE.gd`, `_Scenes/TowerRepairQTE.tscn` |
| Random Events | `_Scripts/Systems/RandomEventManager.gd`, `_Data/Events/*.tres` |
| Nightmares | `_Scripts/Systems/NightmareManager.gd`, `_Scenes/NightmareUI.tscn` |

---

## 🔧 COMMANDS FOR TESTING

```bash
# Run project (when Godot is available)
cd "D:\Godot Project\vo-c"
godot --headless --script -  # Syntax check
godot .  # Full editor

# Git
git status
git add -A
git commit -m "message"
git push origin main
```

---

## 💡 NOTES FOR NEXT SESSION

- Inventory system is functional but needs testing in-game
- ItemDatabase initializes in BaseLevel._ready() - verify it registers all items
- TestItems node in Base.tscn spawns 8 test items around player start
- Press **TAB** to open inventory, **T** for terminal, **E** to interact
- All autoloads working: EventBus, GameManager, SaveSystem, Localization, DialogueSystem
- CRT shader stress effects tied to PlayerStats.stress value