# GAMEPLAY R8 — Sokol & Technical weapon manifests

**Date:** 2026-11-30. **Branch:** `cursor/org-audit-round8-eb88`. **Writes:** queue only (no L1 product).

## Headline

Both Round 8 combat blacks get **add WeaponSet PRIMARY (plus Sokol SECONDARY)** manifests, not `CAN_ATTACK` removal.

## Recommendations

| Unit | Pick | Manifest |
|---|---|---|
| `Ukr_Sokol` | **A** — retail `GLAJarmenKellRifle` + `GLAJarmenKellVehiclePilotSniperRifle` | `mod/work/queue/R8-SOKOL-WEAPON-L1.txt` |
| `Ukr_GAVehicleTechnical` | **A** — `Ukr_TechnicalMachineGunWeapon` on collapsed hull | `mod/work/queue/R8-TECHNICAL-WEAPON-L1.txt` |

### One-line trade-offs

- **Sokol:** Guns restore the 1500 cr Jarmen Kell band and satisfy `CheckCombatWiring`; saboteur `Sabotage*` behaviours + Saboteur command set remain wrong for a sniper until a later hero pass.
- **Technical:** One `WeaponSet` on `Ukr-057` consumes the orphan MG and feeds the existing turret; three-chassis retail parity stays deferred.

## Evidence (read-only)

- Live objects: `Ukr-050_Ukr_Sokol.ini` (no `WeaponSet`, `CAN_ATTACK` @ 114); `Ukr-057_Ukr_GAVehicleTechnical.ini` (`CAN_ATTACK` + turret PRIMARY @ 88-109, no `WeaponSet`).
- Retail refs: `mod/work/review-ring/gp6-retail.txt` (Jarmen Kell weapons @ 225-226; Technical shell @ 234-237).
- Prior diff shape: `mod/work/review-ring/GAMEPLAY-20261128T214842.md` F.2 / Round 6 section 6 #1.

## Integrator

Apply manifests in queue order; run `CheckCombatWiring.ps1` after both merges.