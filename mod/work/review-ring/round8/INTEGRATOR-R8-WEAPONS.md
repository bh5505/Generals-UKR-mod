# INTEGRATOR R8-WEAPONS — Sokol + Technical WeaponSet (L1)

**Decision:** gameplay option **A** for both packages (`GAMEPLAY-R8-WEAPONS.md`, orchestrator accepted).  
**Branch:** `cursor/org-audit-round8-eb88`  
**Lane:** L1 only — no `Check*.ps1` edits, no CSF, no deploy, no `Generals.exe`.

## Packages

| Package | File | Change |
|---|---|---|
| R8-SOKOL-WEAPON-L1 | `mod/uk/Data/INI/Object/Ukr-050_Ukr_Sokol.ini` | Insert PRIMARY `GLAJarmenKellRifle` + SECONDARY `GLAJarmenKellVehiclePilotSniperRifle` after `KindOf` |
| R8-TECHNICAL-WEAPON-L1 | `mod/uk/Data/INI/Object/Ukr-057_Ukr_GAVehicleTechnical.ini` | Insert PRIMARY `Ukr_TechnicalMachineGunWeapon` after `ArmorSet` / before BUILD VARIATIONS comment |

**Order:** Sokol applied and gated, then Technical applied and gated. Both **PASS** (no rollback).

**Nesting:** +1 `WeaponSet`/`End` pair per file (Sokol 1 header + 1 col-0 `End`; Technical same).

## Gates (post–both packages, verbatim)

### `pwsh tools/CheckCombatWiring.ps1`

```

--- CommandSet -> CommandButton (our sets only) ---
  buttons referenced: 0

--- CommandButton -> Object / Upgrade (our buttons only) ---
  object refs: 0   upgrade refs: 0

--- reachability ---
  NOTE Ukr_FPVDrone has no construct button in any CommandSet
  NOTE Ukr_Bober has no construct button in any CommandSet
  NOTE Ukr_SpyDrone has no construct button in any CommandSet
  NOTE Ukr_GAVehicleTechnical has no construct button in any CommandSet

--- Object -> CommandSet (our objects only) ---
  all our Object CommandSet refs resolve

warnings (pre-existing, not this package): 0
RESULT: PASS
```

### `pwsh tools/CheckBlockNesting.ps1`

```

=== CheckBlockNesting summary ===
   files scanned        : 94
   ERRORS               : 0
   warnings             : 4
   WARN    Ukr-005_Ukr_GLACommandCenter.ini: 1 column-0 field line(s), e.g. L691: Behavior = FlammableUpdate ModuleTag_19
   WARN    Ukr-007_Ukr_Zel_UkraineCommandCenter.ini: 1 column-0 field line(s), e.g. L673: Behavior = FlammableUpdate ModuleTag_19
   WARN    Ukr-009_Ukr_Hrom_UkraineCommandCenter.ini: 1 column-0 field line(s), e.g. L673: Behavior = FlammableUpdate ModuleTag_19
   WARN    Ukr-011_Ukr_Melnik_UkraineCommandCenter.ini: 1 column-0 field line(s), e.g. L673: Behavior = FlammableUpdate ModuleTag_19

RESULT: PASS - every column-0 block header has a matching End, and no End closes nothing
```

### `tools/CheckSubObjects.ps1`

Not run to completion on this pod (`Cannot find drive` / script expects `C:` art tree).

## Queue

Manifests marked **APPLIED** and moved to `mod/work/queue/done/`.

## Summary

| Package | Gate result |
|---|---|
| R8-SOKOL-WEAPON-L1 | **PASS** |
| R8-TECHNICAL-WEAPON-L1 | **PASS** |