# INTEGRATOR R8-B3 — Zelenskyy Arms Dealer Light Tank (L3)

**Decision:** R8-B3 (architect-approved, `ROUND8-SYNTHESIS.md` / `ORCHESTRATOR-ROUND8-DISPATCH.md`)  
**Lane:** L3 `mod/uk/Data/INI/CommandSet/UkraineCommandSet.ini` only  
**Branch:** `cursor/org-audit-round8-eb88`

## Before

| CommandSet | slot 5 | slot 6 |
|---|---|---|
| `Ukr_Zel_GLAArmsDealerCommandSet` | `Ukr_Command_ConstructInflatableHimars` | `Ukr_Command_ConstructInflatableT72` |
| `Ukr_Zel_GLAArmsDealerCommandSetDelivered` | `Ukr_Command_ConstructInflatableHimars` | `Ukr_Command_ConstructInflatableT72` |

`CheckAICommandSets.ps1`: **FAIL — 2 gap(s)** (`teamUkrWave2FastZelenskyy`, `teamUkrWave2MixedZelenskyy` → `Ukr_GALightTank` unreachable on Zelenskyy Arms Dealer).

## After

| CommandSet | slot 5 | slot 6 |
|---|---|---|
| `Ukr_Zel_GLAArmsDealerCommandSet` | `Ukr_Command_ConstructUkrLightTank` | `Ukr_Command_ConstructInflatableT72` |
| `Ukr_Zel_GLAArmsDealerCommandSetDelivered` | `Ukr_Command_ConstructUkrLightTank` | `Ukr_Command_ConstructInflatableT72` |

PART G comment block (~687) updated: B3 applied, slot-5 HIMARS decoy displaced.

## Gates

```
pwsh tools/CheckAICommandSets.ps1
RESULT: PASS - every AI army-team unit is buildable from its own general's producer command set
```

`ValidateCommandSets.ps1` not run on this pod (script hardcodes `C:` paths).

## Queue

`mod/work/queue/ROUND7-B3-E1.md`: B3 marked done; E1 (ScudStormInitiated) unchanged.

## Out of scope (per brief)

No deploy, no L1 object INI, no `Generals.exe`, no E1 audio.