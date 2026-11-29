# CcAnimRetarget.ps1 - point CC Animation= lines at the animations our own models ship.
# After FixHierIdentity the CC models register anims as <UKRmodel>.<UKRmodel>
# (lookup is case-insensitive). The old INI values named the BASE GLA anims, which
# resolve against the base skeleton - the wrong rig for our geometry.
param([Parameter(Mandatory=$true)][string]$Ini)
$ErrorActionPreference = 'Stop'
$lines = [System.IO.File]::ReadAllLines($Ini)

# base anim name (upper) -> our anim name (as it appears in the INI, mixed case ok)
$map = @{
  'UBCMDHQS'      = 'UKRCMDHQ'
  'UBCMDHQS_D'    = 'UKRCMDHQ_D'
  'UBCMDHQS_E'    = 'UKRCMDHQ_E'
  'UBCMDHQS_N'    = 'UKRCMDHQ_N'
  'UBCMDHQS_DN'   = 'UKRCMDHQ_DN'
  'UBCMDHQS_EN'   = 'UKRCMDHQ_EN'
  'UBCMDHQEG'     = 'UKRCMDHQEG'
  'UBCMDHQEG_D'   = 'UKRCMDHQEG_D'
  'UBCMDHQEG_E'   = 'UKRCMDHQEG_E'
  'UBCMDHQEG_N'   = 'UKRCMDHQEG_N'
  'UBCMDHQEG_DN'  = 'UKRCMDHQEG_DN'
  'UBCMDHQEG_EN'  = 'UKRCMDHQEG_EN'
  'UBCMDHQEG_S'   = 'UKRCMDHQEG'
  'UBCMDHQEG_DS'  = 'UKRCMDHQEG_D'
  'UBCMDHQEG_ES'  = 'UKRCMDHQEG_E'
  'UBCMDHQEG_NS'  = 'UKRCMDHQEG_N'
  'UBCMDHQEG_DNS' = 'UKRCMDHQEG_DN'
  'UBCMDHQEG_ENS' = 'UKRCMDHQEG_EN'
}
$n = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^(\s*Animation\s*=\s*)([A-Za-z0-9_]+)\.([A-Za-z0-9_]+)(\s*)$') {
    $pre = $matches[1]; $file = $matches[2]; $anim = $matches[3]; $post = $matches[4]
    $key = $anim.ToUpper()
    if ($map.ContainsKey($key)) {
      $new = $map[$key]
      $lines[$i] = $pre + $new + '.' + $new + $post
      $n++
    }
  }
}
"retargeted $n Animation= lines"
[System.IO.File]::WriteAllLines($Ini, $lines)
