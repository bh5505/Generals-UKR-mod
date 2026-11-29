# ConvertModel.ps1 - GENERIC donor->UKR model converter. One call converts one .w3d.
#
# Applies every rule we have learned the hard way:
#   * model identity (HIER + ANIM name/hier + HLOD name/hier) -> <NewModel>  (unique, no base clash)
#   * every mesh (0x1F) -> <Tag><MESH>  (<=15 chars; kills cross-file geometry bleed + base art bleed)
#   * every HLOD sub-object (0x704) -> "<NewModel>.<Tag><MESH>"  (dotted; bare names make the model
#     render as nothing and any HideSubObject on them hard-crashes)
#   * every texture (0x32) -> "ukr_<name>.tga" (lowercase)
#
# Usage:
#   ConvertModel.ps1 -SrcFile <base.w3d> -NewModel UKRSUPPLY -Tag S1 -OutDir <shipdir> [-DryRun]
param(
  [Parameter(Mandatory=$true)][string]$SrcFile,
  [Parameter(Mandatory=$true)][string]$NewModel,
  [Parameter(Mandatory=$true)][string]$Tag,
  [Parameter(Mandatory=$true)][string]$OutDir,
  [switch]$DryRun,
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work\conv',
  [string]$Tools   = 'C:\Users\libby\Default Project\tools'
)
$ErrorActionPreference = 'Stop'
if ($NewModel.Length -gt 15) { throw "NewModel too long (max 15): $NewModel" }
if ($Tag.Length -gt 4) { throw "Tag too long (max 4): $Tag" }
New-Item -ItemType Directory -Force $WorkDir | Out-Null

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# ---------- 1. inspect the source ----------
$b = [System.IO.File]::ReadAllBytes($SrcFile)
$hier = $null; $hlod = $null
$meshes = New-Object System.Collections.Generic.List[string]
$textures = New-Object System.Collections.Generic.List[string]
function Scan([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $e) { break }
    if ($cid -eq 0x101 -and $size -ge 24) { $script:hier = (Str $b ($data + 4) 16) }
    elseif ($cid -eq 0x701 -and $size -ge 40) { $script:hlod = (Str $b ($data + 8) 16) }
    elseif ($cid -eq 0x1F -and $size -ge 108) { $script:meshes.Add((Str $b ($data + 8) 16)) }
    elseif ($cid -eq 0x32 -and $size -ge 4) {
      $cap = [Math]::Min($size, 64)
      $t = Str $b $data $cap
      if ($t -and $script:textures -notcontains $t) { $script:textures.Add($t) }
    }
    elseif ($raw -band 0x80000000) { Scan $data ($data + $size) }
    $p = $data + $size
  }
}
$script:hier = $null; $script:hlod = $null; $script:meshes = $meshes; $script:textures = $textures
Scan 0 $b.Length
if (-not $hlod) { throw "no HLOD in $SrcFile" }

# ---------- 2. build the maps ----------
$tab = [string][char]9
$meshRows = New-Object System.Collections.Generic.List[string]
$meshSeen = @{}
foreach ($m in $meshes) {
  $mu = $m.ToUpper()
  if ($meshSeen.ContainsKey($mu)) { continue }
  $meshSeen[$mu] = 1
  $nv = ($Tag.ToUpper() + $mu)
  if ($nv.Length -gt 15) { $nv = ($Tag.ToUpper() + $mu.Substring(0, 15 - $Tag.Length)) }
  $meshRows.Add($mu + $tab + $nv)
}
$meshTsv = Join-Path $WorkDir ($NewModel + '.mesh.tsv')
[System.IO.File]::WriteAllLines($meshTsv, $meshRows, (New-Object System.Text.UTF8Encoding($false)))

$texRows = New-Object System.Collections.Generic.List[string]
foreach ($t in $textures) {
  $leaf = ($t -replace '^.*[\\/]', '')
  $stem = ($leaf -replace '\.[A-Za-z0-9]+$', '')
  $new = 'ukr_' + $stem.ToLower() + '.tga'
  $texRows.Add($t + $tab + $new)
}
$texTsv = Join-Path $WorkDir ($NewModel + '.tex.tsv')
[System.IO.File]::WriteAllLines($texTsv, $texRows, (New-Object System.Text.UTF8Encoding($false)))

if ($DryRun) {
  "DRY RUN  $([System.IO.Path]::GetFileName($SrcFile)) -> $NewModel (tag $Tag)"
  "  hier=$hier  hlod=$hlod"
  "  meshes=$($meshRows.Count)  textures=$($texRows.Count)"
  return
}

# ---------- 3. convert ----------
$p1 = Join-Path $WorkDir ($NewModel + '.p1.w3d')
$out = Join-Path $OutDir ($NewModel + '.w3d')
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DPatch.ps1') `
  -Src $SrcFile -Dst $p1 -OldModel $hier -NewModel $NewModel -MeshMapFile $meshTsv 2>&1 | Out-Null
if ($hier.ToUpper() -ne $hlod.ToUpper()) {
  powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DPatch.ps1') `
    -Src $p1 -Dst $p1 -OldModel $hlod -NewModel $NewModel 2>&1 | Out-Null
}
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DRebuild.ps1') `
  -Src $p1 -Dst $out -MapFile $texTsv 2>&1 | Out-Null

# ---------- 4. dot the sub-objects (required) ----------
$b2 = [System.IO.File]::ReadAllBytes($out)
$fixed = 0
function DotSubs([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b2 $p
    $raw = U32 $b2 ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $e) { break }
    if ($cid -eq 0x704 -and $size -ge 36) {
      $cur = Str $b2 ($data + 4) 32
      if ($cur.IndexOf('.') -lt 0) {
        $new = $NewModel.ToUpper() + '.' + $cur
        if ($new.Length -le 31) {
          for ($k = 0; $k -lt 32; $k++) { $b2[$data + 4 + $k] = 0 }
          $bytes = [System.Text.Encoding]::ASCII.GetBytes($new)
          [Array]::Copy($bytes, 0, $b2, $data + 4, $bytes.Length)
          $script:fixed++
        }
      }
    }
    elseif ($raw -band 0x80000000) { DotSubs $data ($data + $size) }
    $p = $data + $size
  }
}
$script:fixed = 0
DotSubs 0 $b2.Length
if ($script:fixed -gt 0) { [System.IO.File]::WriteAllBytes($out, $b2) }

"{0,-28} -> {1,-22} meshes={2,3} tex={3,3} subsDotted={4,3} {5,9} bytes" -f `
  (Split-Path $SrcFile -Leaf), ($NewModel + '.w3d'), $meshRows.Count, $texRows.Count, $script:fixed, (Get-Item $out).Length
