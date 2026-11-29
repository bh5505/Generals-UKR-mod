# UiManifest.ps1 - resolve every ButtonImage our mod uses to its base MappedImage
# (texture + rect), so the cameo rebuild knows exactly what to repaint.
# Output: mod\work\ui\manifest.tsv  (name, texW, texH, texture, left, top, right, bottom, w, h, status)
param(
  [string]$ModRoot = 'C:\Users\libby\Default Project\mod\uk',
  [string]$BaseMi  = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages',
  [string]$Out     = 'C:\Users\libby\Default Project\mod\work\ui\manifest.tsv'
)
$ErrorActionPreference = 'Stop'

# ---- 1. every ButtonImage referenced by our CommandButtons ----
# Both files matter: the generated clone file AND the hand-written one. Missing the second
# left 13 buttons unmapped on the first pass (caught by UiFinalCheck).
$used = @{}
foreach ($f in (Get-ChildItem (Join-Path $ModRoot 'Data\INI\CommandButton') -Filter *.ini)) {
  foreach ($line in [System.IO.File]::ReadLines($f.FullName)) {
    if ($line -match '^\s*ButtonImage\s*=\s*([A-Za-z0-9_]+)') { $used[$Matches[1]] = $true }
  }
}

# ---- 2. parse every base MappedImage block ----
$mi = @{}
foreach ($f in (Get-ChildItem $BaseMi -Recurse -Filter *.INI)) {
  $t = [System.IO.File]::ReadAllText($f.FullName)
  foreach ($m in [regex]::Matches($t, 'MappedImage\s+([A-Za-z0-9_]+)\s*\r?\n(.*?)\r?\nEnd', 'Singleline')) {
    $name = $m.Groups[1].Value
    $body = $m.Groups[2].Value
    $tex = ''; $tw = 0; $th = 0; $l = 0; $tp = 0; $r = 0; $b = 0; $st = 'NONE'
    if ($body -match 'Texture\s*=\s*(\S+)')          { $tex = $Matches[1] }
    if ($body -match 'TextureWidth\s*=\s*(\d+)')     { $tw  = [int]$Matches[1] }
    if ($body -match 'TextureHeight\s*=\s*(\d+)')    { $th  = [int]$Matches[1] }
    if ($body -match 'Status\s*=\s*(\S+)')           { $st  = $Matches[1] }
    if ($body -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $l = [int]$Matches[1]; $tp = [int]$Matches[2]; $r = [int]$Matches[3]; $b = [int]$Matches[4]
    }
    # first definition wins, matching the engine's first-wins prototype registry
    if (-not $mi.ContainsKey($name)) {
      $mi[$name] = [pscustomobject]@{
        Name = $name; Texture = $tex; TexW = $tw; TexH = $th
        Left = $l; Top = $tp; Right = $r; Bottom = $b; W = ($r - $l); H = ($b - $tp); Status = $st
        File = $f.Name
      }
    }
  }
}

$rows = @()
foreach ($n in ($used.Keys | Sort-Object)) {
  if ($mi.ContainsKey($n)) {
    $e = $mi[$n]
    $rows += [pscustomobject]@{
      Name = $n; Texture = $e.Texture; TexW = $e.TexW; TexH = $e.TexH
      Left = $e.Left; Top = $e.Top; Right = $e.Right; Bottom = $e.Bottom
      W = $e.W; H = $e.H; Status = $e.Status
    }
  } else {
    $rows += [pscustomobject]@{
      Name = $n; Texture = '*** UNRESOLVED ***'; TexW = 0; TexH = 0
      Left = 0; Top = 0; Right = 0; Bottom = 0; W = 0; H = 0; Status = 'NONE'
    }
  }
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("name`ttexture`ttexW`ttexH`tleft`ttop`tright`tbottom`tw`th`tstatus")
foreach ($x in $rows) {
  [void]$sb.AppendLine(($($x.Name, $x.Texture, $x.TexW, $x.TexH, $x.Left, $x.Top, $x.Right, $x.Bottom, $x.W, $x.H, $x.Status) -join "`t"))
}
[System.IO.File]::WriteAllText($Out, $sb.ToString())
"wrote $Out  ($($rows.Count) referenced ButtonImages)"

# console summary of the size histogram - this is how we learn the real cameo sizes
$rows | Group-Object W, H | Sort-Object Count -Descending | ForEach-Object {
  "  {0,-9} x{1}" -f $_.Name, $_.Count
}
"--- textures needed ---"
$rows | Group-Object Texture | Sort-Object Name | ForEach-Object { "  $($_.Name)  ($($_.Count))" }
