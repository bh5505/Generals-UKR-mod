# PrefixSubs.ps1 - give every HLOD sub-object (0x704) its required dotted name:
#   <MODELNAME>.<MESHNAME>
# Meshes loaded inside a W3D register as "<container>.<mesh>" (see W3DAssetManager
# getMeshColorMethods comment). A bare sub-object name therefore never resolves: the engine
# falls through to an on-demand *file* load ("E1HOUSECOLOR01.w3d"), the sub-object comes back
# NULL, the model renders as nothing, and any HideSubObject / animation on that node asserts
# (exception 0x80000003). Base game files all use the dotted form.
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$BackupDir = 'C:\Users\libby\Default Project\mod\work\w3d-backup-pre-subfix'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $BackupDir | Out-Null

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$patchedFiles = 0; $patchedSubs = 0
foreach ($f in (Get-ChildItem $Dir -Filter 'UKR*.w3d' | Sort-Object Name)) {
  Copy-Item $f.FullName (Join-Path $BackupDir $f.Name) -Force
  $b = [System.IO.File]::ReadAllBytes($f.FullName)

  # find the single HLOD name
  $hlod = $null
  function FindHlod([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x701 -and $size -ge 40) { $script:hlod = (Str $b ($data + 8) 16) }
      elseif ($raw -band 0x80000000) { FindHlod $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:hlod = $null
  FindHlod 0 $b.Length
  if (-not $hlod) { Write-Host ("SKIP {0}: no HLOD" -f $f.Name); continue }

  $changed = 0
  function PatchSubs([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x704 -and $size -ge 36) {
        $cur = Str $b ($data + 4) 32
        if ($cur.IndexOf('.') -lt 0) {
          $new = $script:hlod + '.' + $cur
          if ($new.Length -gt 31) { throw ("sub name too long in {0}: {1}" -f $f.Name, $new) }
          for ($k = 0; $k -lt 32; $k++) { $b[$data + 4 + $k] = 0 }
          $bytes = [System.Text.Encoding]::ASCII.GetBytes($new)
          [Array]::Copy($bytes, 0, $b, $data + 4, $bytes.Length)
          $script:changed++
        }
      }
      elseif ($raw -band 0x80000000) { PatchSubs $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:changed = 0
  PatchSubs 0 $b.Length
  if ($script:changed -gt 0) {
    [System.IO.File]::WriteAllBytes($f.FullName, $b)
    $patchedFiles++
    $patchedSubs += $script:changed
    '{0,-22} hlod={1,-16} subs dotted: {2}' -f $f.Name, $hlod, $script:changed
  } else {
    '{0,-22} hlod={1,-16} already dotted' -f $f.Name, $hlod
  }
}
''
"files patched: $patchedFiles   sub-objects renamed: $patchedSubs"
