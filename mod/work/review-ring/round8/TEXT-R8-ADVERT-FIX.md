# TEXT R8 — advert-vs-build L5 fixes

**Branch:** `cursor/org-audit-round8-eb88`  
**Lane:** L5 (`tools/CsfEdit.ps1`)  
**Baseline:** `TEXT-LEAD-ROUND8.md`  
**Pairs:** `csf-r8-advert-fix-pairs.tsv`  
**Verify:** `CsfVerify` (13 in-place replacements; check 3 FAIL expected) + `CheckTextCoverage` → **CLEAN** (2026-11-30)

**Keys changed:** **13** (0 additions; label order unchanged)

---

## Before → after (player-facing)

| Label | Before | After | INI evidence |
|---|---|---|---|
| `TOOLTIP:UkrBioMelnyk` | More infantry, sooner, than anything that can kill them. | Same infantry roster as Ukraine; no extra training or build bonuses in this build. | `ARCHITECT-ROUND8.md` — Melnyk template = base mechanics |
| `GUI:UkrFeaturesMelnyk` | Mass mobilisation | Barracks infantry and the mobilisation nexus | `SCIENCE_UkrMobilise` unwired; mobilisation point on all barracks (`UkraineCommandSet.ini` slot 4) |
| `GUI:UkrFeaturesZelenskyy` | Air defence and war economy | Air defence and field sustainment | Zel rank-3 sustainment sciences wired; no economy mechanic |
| `CONTROLBAR:ToolTipUkrMobilisationPoint` | Keeps pushing mobilised infantry forward… | Angry-mob nexus; spawns irregular infantry in bursts; Palace + Barracks | `Ukr-047` `MOB_NEXUS` + `SpawnBehavior` (30 s, retail angry mob templates) |
| `CONTROLBAR:UkrToolTipMobilisationPoint` | (same stale line) | Same as wired key above | Orphan duplicate; kept in sync |
| `CONTROLBAR:ToolTipConstructUkrLightTank` | Cheap enough to lose. | Costs 900 credits and needs Motor Pool. | `Ukr-052` `BuildCost = 900`; `SCIENCE_UkrMotorPool` prerequisite |
| `OBJECT:UkrPickup` | Pickup (DShK) | Pickup with MG *(follow-up)* | `Ukr-057` `Ukr_TechnicalMachineGunWeapon` |
| `CONTROLBAR:ConstructUkrPickup` | &Pickup (DShK) | &Pickup with MG | Matches display name |
| `CONTROLBAR:ToolTipUkrPickup` | Heavy machine gun. | Mounted machine gun. | Weapon set landed R8-TECHNICAL-WEAPON-L1 |
| `OBJECT:StingerSoldier` | Stinger Soldier | Igla operator | `Ukr-031:455` `SpawnTemplateName = GLAInfantryStingerSoldier` (retail template) — **CSF stopgap** |
| `CONTROLBAR:ToolTipUkrMobilise` | Recruiting offices / ambush volunteers | Not purchasable in this build (no rank panel button) | `UkraineHandwrittenButtons.ini` purchase commented; no `OCL_UkrMobilise` |
| `CONTROLBAR:ToolTipUkrArtillery1` | Towed guns… | Same + science not on rank panel yet | `HandwrittenButtons.ini` Artillery1 commented |
| `CONTROLBAR:ToolTipUkrArtillery2` | SP guns… | Same + science not on rank panel yet | Artillery2 commented |

---

## Igla spawner — integrator proposal (L1)

**Preferred (clean):**

1. Add infantry object e.g. `Ukr_GLAInfantryIglaOperator` (Side `Ukraine`, clone stinger-site crew stats).
2. `DisplayName = OBJECT:UkrIglaOperator` (new CSF key when integrator merges).
3. `Ukr-031_Ukr_GLAStingerSite.ini` → `SpawnTemplateName = Ukr_GLAInfantryIglaOperator`.
4. Revert or narrow `OBJECT:StingerSoldier` override if retail GLA skirmish is ever needed in same install.

**Interim (shipped this commit):** `OBJECT:StingerSoldier` → `Igla operator` masks the retail label for Igla Post spawns only via overlay CSF.

---

## Residual (not L5 — architect / integrator / gameplay)

| Item | Owner | Note |
|---|---|---|
| ~~Pickup weapon~~ | ~~L1~~ | **Closed:** `Ukr-057` `WeaponSet` + `Ukr_TechnicalMachineGunWeapon` (follow-up L5 below) |
| Mobilisation spawns retail `GLAInfantryAngryMob*` models | L1/L6 | Thematic Ukraine infantry, not GLA gypsy mob cast |
| `SCIENCE_UkrMobilise` + `OCL_UkrMobilise` | L4 / architect | Wire rank-8 button or delete science |
| Artillery1/2 sciences + barrels | gameplay | Commented buttons; copy now honest |
| Rank-3 `EmergencyRepair` vs Zel `Sustainment` onboarding | integrator / product | Three generals see vanilla repair strings |
| B-09 palace upgrade names (#10) | L5 when package lands | Held |
| `CheckDisplayNames.ps1` hardcoded paths | integrator | False FAIL on cloud agents |
| Melnyk unique mechanics package | architect | Portrait-only general; features text now honest |

---

## Follow-up: Pickup MG (R8-TECHNICAL-WEAPON-L1)

After `Ukr-057` gained `PRIMARY Ukr_TechnicalMachineGunWeapon`, the initial advert pass (“no mounted weapon”) was wrong.

**+5 keys** via `csf-r8-pickup-mg-pairs.tsv` (2026-11-30):

| Label | New text |
|---|---|
| `OBJECT:UkrPickup` | Pickup with MG |
| `CONTROLBAR:ConstructUkrPickup` | &Pickup with MG |
| `CONTROLBAR:ToolTipUkrPickup` | …Mounted machine gun. Paper armour. |
| `CONTROLBAR:UkrConstructPickup` | (orphan duplicate, synced) |
| `CONTROLBAR:UkrToolTipPickup` | (orphan duplicate, synced) |

No **DShK** in copy — weapon INI name is `Ukr_TechnicalMachineGunWeapon`, not a DShK template.

---

## Reproduce

```bash
cd /agent/repos/generals-ukr-mod
powershell -NoProfile -ExecutionPolicy Bypass -File tools/CsfEdit.ps1 \
  -In mod/uk/Data/English/generals.csf \
  -Out /tmp/test.csf \
  -PairsFile mod/work/review-ring/round8/csf-r8-advert-fix-pairs.tsv
powershell -NoProfile -ExecutionPolicy Bypass -File tools/CheckTextCoverage.ps1 \
  -CsfPath mod/uk/Data/English/generals.csf \
  -IniDir mod/uk/Data/INI
```