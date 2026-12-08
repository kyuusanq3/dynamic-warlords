# Dynamic Warlords — Phase 0 / Phase 1

Fort Greymoor occupation loop. Cleared forts get a named warlord and harder bandits after a short wait. Killing the warlord restarts the timer.

## What works now

| Phase | Behavior |
|---|---|
| **0** | Plugin loads, `DW_Controller` starts, notification: **Dynamic Warlords loaded.** |
| **1** | Clear Fort Greymoor → wait **0.25** in-game days (~6 hours) → re-enter the fort → 3 melee + 2 missile bandits + **Krag the Bloodied** spawn. Kill Krag → timer restarts. |

Later phases (not built yet): multi-fort registry, procedural names/traits, escalation tiers, home raids, MCM.

## Requirements

- Skyrim SE/AE + **SKSE64**
- No other soft requirements for Phase 1

## Build

```powershell
cd C:\dev\proj\skyrimmods\dynamic-warlords
.\build.ps1      # Mutagen ESP + Papyrus compile
.\install.ps1    # copy into MO2 mods\CUSTOM - Dynamic Warlords
```

Then in MO2: enable **CUSTOM - Dynamic Warlords**, put it near the bottom of the load order.

## In-game test (Phase 0 + 1)

1. Enable Papyrus logging in `Skyrim.ini` / `SkyrimCustom.ini`:

   ```
   [Papyrus]
   bEnableTrace=1
   bEnableLogging=1
   bLoadDebugInformation=1
   ```

2. Start a **new game** (or a save that has never loaded this ESP).
3. **Phase 0 check:** you should see `Dynamic Warlords loaded.` shortly after load. Log line: `[DW] OnInit: controller started.`
4. `coc FortGreymoorExterior01` (or walk there). Clear the fort normally.
5. Notification: `You have cleared the fort. The land will not stay quiet.`
6. Leave. Wait/sleep ~6+ in-game hours (`RespawnDays = 0.25`).
7. Re-enter Fort Greymoor grounds. Notification: `A new warlord has claimed this place.`
8. Fight **Krag the Bloodied** + bandits. On Krag's death: timer starts again.
9. Leave, wait, re-enter → occupation repeats.

Logs: `Documents\My Games\Skyrim Special Edition\Logs\Script\Papyrus.0.log`

## Tuning

Script properties on `DW_Controller` (edit in the Mutagen builder, rebuild):

| Property | Phase-1 default | Notes |
|---|---|---|
| `RespawnDays` | `0.25` | Set `3.0` for a real cadence |
| `PollHours` | `1.0` | Game-time poll while idle |
| `TargetLocation` | Fort Greymoor | Swap later for a FormList |

## Project layout

```
dynamic-warlords/
  DynamicWarlords.esp
  Seq/DynamicWarlords.seq
  Scripts/*.pex
  Scripts/Source/*.psc
  Build/DynamicWarlords.Build/Program.cs   # Mutagen ESP generator
  build.ps1 / compile.ps1 / install.ps1
```

## Contributing

Before you fix a bug or add a feature, read [AGENTS.md](AGENTS.md). In short: find the root cause, take the simpler route, keep failure points few, and change the design instead of adding band-aids.

## Known Phase-1 limits

- Spawns anchor near the **player** (no hand-placed XMarkers yet).
- Only Fort Greymoor.
- Boss is a templated Nord bandit chief with a fixed name + HP buff.
- PlaceAtMe actors do not drive vanilla `Location.IsCleared`; we track boss death ourselves so the loop can repeat.
