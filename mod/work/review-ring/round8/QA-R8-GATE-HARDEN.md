# QA Round 8 -- gate harden (Red Team R8 bypasses)

**Branch:** `cursor/org-audit-round8-eb88`  
**Scope:** tools only (no product INI/art edits)

## Summary

| Gate | R8 bypass | Fix | SelfTest |
|---|---|---|---|
| `Check-DuplicateCameos.ps1` | `-MinColours 256` -> 0 in-scope, exit 0 | `Test-CameoCoverageVerdict`: fail when `inScope=0` and `tgaCells>0` | PASS (hash dup + fail-closed cases) |
| `CheckVehicleArmor.ps1` | `Armor = NoSuchArmorAT_ALL` -> PASS | Resolve `Armor =` against overlay `Armor` blocks + retail `Armor.ini` (or `tools/qc/RetailArmorAllowlist.txt` in CI) | PASS (9/9 incl. `Faulty_BadArmorName`) |
| `CheckMappedImageDecl.ps1` | duplicate `MappedImage` blocks invisible | `Find-DuplicateMappedImages` on parsed blocks; cross-ref `CheckDuplicates.ps1` | PASS (cases 1-4 incl. duplicate) |

## Commands and output

### Check-DuplicateCameos.ps1 -SelfTest

```
pwsh -NoProfile -File tools/Check-DuplicateCameos.ps1 -SelfTest
```

```
=== SELF TEST ===
   cell1 == cell2 (duplicate expected) : True
   cell1 == cell3 (distinct expected)  : False
   hash-duplicate case: OK
   fail-closed (0 in-scope, all excluded) fires: True
RESULT: PASS - self-test detected duplicate hash AND refuses vacuous zero-scope PASS
```

Exit code: **0**

### Check-DuplicateCameos.ps1 red-team attack (-MinColours 256)

```
pwsh -NoProfile -File tools/Check-DuplicateCameos.ps1 -SkipFreshPack -MinColours 256
```

```
   in-scope cells checked: 0   distinct images: 0
   excluded from the check (below 256 colours, still shipped): 204
   ...
RESULT: FAIL - zero in-scope cells (208 mapped .tga cells, 204 below -MinColours 256); refusing vacuous PASS
```

Exit code: **1** (verified: `$LASTEXITCODE -eq 1` after command)

### CheckVehicleArmor.ps1 -SelfTest

```
pwsh -NoProfile -File tools/CheckVehicleArmor.ps1 -SelfTest
```

```
  Faulty_BadArmorName    want=FAIL got=FAIL ok
SELFTEST: PASS - 9/9 cases behave as specified
```

Exit code: **0**

### CheckVehicleArmor.ps1 inject (Red Team Claim 6)

```
pwsh -NoProfile -File tools/CheckVehicleArmor.ps1 -Overlay /tmp/r8-armor-inject2
```

```
FAIL Ukr_R8_BadArmor  [inject.ini]
     ArmorSet references unknown armour name(s): NoSuchArmorAT_ALL
RESULT: FAIL - 1 object(s) with no armour
```

Exit code: **1**

### CheckMappedImageDecl.ps1 -SelfTest

```
pwsh -NoProfile -File tools/CheckMappedImageDecl.ps1 -SelfTest
```

```
  case 4  DUPLICATE (two MappedImage UkrSelfTestDup blocks)   : hits=1  OK (fired)
     UkrSelfTestDup (first at block index 0, again at 1)
  (overlay-wide duplicate scan: tools\CheckDuplicates.ps1 -IniDir mod\uk\Data\INI)
RESULT: PASS - the gate fires on broken input and stays silent on correct input
```

Exit code: **0**

### Regression (real tree, default flags)

```
pwsh -NoProfile -File tools/Check-DuplicateCameos.ps1 -SkipFreshPack
pwsh -NoProfile -File tools/CheckVehicleArmor.ps1
```

- DuplicateCameos: **PASS** (204 in-scope / 203 distinct)
- VehicleArmor: **PASS** (0 FAIL on `mod/uk/Data/INI/Object`)