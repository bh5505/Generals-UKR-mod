# FINDING: `Check-PlaceholderArt` flags the drawing and passes the wash

**Status:** confirmed numerically, reproduced with the tool's own control construction.
**Severity:** the gate is a false-negative generator on exactly the failure it exists to catch,
and a false-positive generator on the art we want. It has been certifying washes.
**Tool:** `tools\Check-PlaceholderArt.ps1`
**Reproduction:** `tools\AD8-PlaceholderBlindness.ps1` (self-contained, no ship-tree reads)

---

## The four numbers

| control | colours | dominant % | edge/px | verdict |
|---|---|---|---|---|
| the tool's own "healthy" control (a gradient) | 48 | 2.1 | 4.00 | **passes** |
| a drawn icon (ring + bar, 2 colours) | 2 | 74.4 | 21.06 | **PLACEHOLDER** |

The wash passes. The drawing fails. Every column points the right way except the one the tool reads.

## Root cause — line 81

The self-test builds its "healthy" control as a **vertical gradient**:

```powershell
else { $g = [int](20 + ($y * 4)); ... }   # graded column, 48 distinct values down the cell
```

A gradient is a wash. It has no structure, no edges, no object. By choosing it as the control that
must *pass*, the self-test validates the rule against the one class of image the rule was written to
reject. The test can therefore never discover that the rule is blind to washes — it is calibrated on
one.

## Why the rule cannot see the difference

`Test-IsPlaceholder` decides from two facts:

```powershell
if ($st.Distinct -le 6)          { return $true }   # few colours => placeholder
if ($st.DominantPct -ge 88)      { return $true }   # one flat fill => placeholder
```

Both are **colour-count** facts. A stencil icon is *defined* by a small deliberate palette on a flat
ground, so a good 60x48 faction icon sits at 2–6 colours by design and is structurally
indistinguishable from a flat fill under this rule. The gradient control sits at 48 because a gradient
manufactures one new colour per row — it passes *because it is noisy*, not because it is art.

**Edge density is the one measure that separates structure from fill, and the rule does not consult
it at all.** In the table above it is the only column in which the two controls differ in the correct
direction (4.00 wash vs 21.06 drawing, a 5x separation).

## Consequence

Any batch audited by this gate got a PASS that means "not audited". Specifically it cannot detect:

- a flat flag-colour fill (the actual Grok failure) if the fill is dithered or gradient-shaded,
- a cell that is a blurred smear of a neighbouring cell,
- a cell that is correct art but uses the intended 2-colour stencil palette (falsely flagged).

## Correct rule

Placeholder = **flat AND structureless**. Require both, and require edge density to be low:

```
is_placeholder = (edge_density < 3.0) AND (distinct_colours <= 6 OR dominant_pct >= 88)
```

and the self-test must include **three** controls, not two:

| control | must be |
|---|---|
| flat single-colour fill | flagged |
| vertical gradient (wash) | **flagged** |
| 2-colour drawn icon (ring + bar) | **not** flagged |

The gradient control is the case this tool currently misses, and it is the exact shape of the
incident it was written for.

## The generalisable lesson

> A self-test is only as good as its control's *relevance*. Validating a rule against an input that
> belongs to the class the rule is meant to reject produces a test that passes forever and proves
> nothing.

This is the `CheckBlockNesting` story again: a gate validated on an input it could not fail on.

## Not fixed by me

`Check-PlaceholderArt.ps1` is shared tooling and fixing it changes gate semantics across the
project; it belongs with the gate owner, not with an art run. Reported, not patched.
