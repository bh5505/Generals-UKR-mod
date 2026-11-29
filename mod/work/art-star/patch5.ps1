$p = "C:\Users\libby\Default Project\tools\ART-CBLogoFix.cs"
$c = Get-Content $p -Raw

# 1. glyph height formula: keep it on CELL height (the interior height differs per state and
#    made the four states inconsistent).
$c = $c.Replace(
"        int gh = (int)Math.Round((iy1 - iy0 + 1) * (flatPlate ? 0.92 : 1.0) * GLYPH_FRAC);
        gh = Math.Max(11, gh);",
"        int gh = (int)Math.Round(ch * GLYPH_FRAC);
        gh = Math.Max(11, gh);")

# 2. the flat-plate fill must happen AFTER ink sampling: the gold star IS the ink source on the
#    idle state, so filling first erased it and left nothing to sample.
$flatStart = $c.IndexOf("        // FLAT mode (the two bevelled states).")
$flatEnd   = $c.IndexOf("        // ---- 2. ink: the state's own device colour.")
if ($flatStart -lt 0 -or $flatEnd -lt 0) { Write-Output "FLAT MARKERS NOT FOUND"; exit 1 }
$flatBlock = $c.Substring($flatStart, $flatEnd - $flatStart)
$c = $c.Substring(0, $flatStart) + $c.Substring($flatEnd)

# reinsert the flat block right before the rebuild step
$reinsertAt = $c.IndexOf("        // ---- 4. rebuild the plate under the DEVICE ONLY.")
if ($reinsertAt -lt 0) { Write-Output "REBUILD MARKER NOT FOUND"; exit 1 }
$c = $c.Substring(0, $reinsertAt) + $flatBlock + $c.Substring($reinsertAt)

Set-Content $p $c -Encoding ASCII
Write-Output "patched: ink sampled before the flat fill; glyph height back on cell height"
