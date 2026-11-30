# AcpBridge.ps1 - shared queue between Cursor Project Ukraine and OpenCode ACP.
# Pure ASCII (AGENTS.md). Nested functions use $script: state only.
#
# Actions: init | enqueue | claim | complete | fail | list | status | heartbeat | smoke
param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('init','enqueue','claim','complete','fail','list','status','heartbeat','smoke')]
  [string]$Action,

  [string]$Id = '',
  [string]$Title = '',
  [string]$Role = '',
  [string]$Lane = 'none',
  [string]$Body = '',
  [string]$BodyFile = '',
  [string]$Agent = '',
  [string]$Summary = '',
  [string]$Reason = '',
  [string]$Artifacts = '',
  [string]$Root = ''
)

$ErrorActionPreference = 'Stop'

if (-not $Root) {
  $script:BridgeRoot = Join-Path (Split-Path $PSScriptRoot -Parent) 'mod\work\acp-bridge'
} else {
  $script:BridgeRoot = $Root
}

$script:Inbox    = Join-Path $script:BridgeRoot 'inbox'
$script:Claimed  = Join-Path $script:BridgeRoot 'claimed'
$script:Done     = Join-Path $script:BridgeRoot 'done'
$script:Failed   = Join-Path $script:BridgeRoot 'failed'
$script:StatusDir = Join-Path $script:BridgeRoot 'status'
$script:Examples = Join-Path $script:BridgeRoot 'examples'

function Get-NowStamp {
  # DateTimeOffset: PS 5.1 DateTime.ToString('zzz') is not portable across hosts.
  return [DateTimeOffset]::Now.ToString('yyyy-MM-ddTHH:mm:sszzz')
}

function Ensure-Dirs {
  foreach ($d in @($script:BridgeRoot, $script:Inbox, $script:Claimed, $script:Done, $script:Failed, $script:StatusDir, $script:Examples)) {
    if (-not (Test-Path -LiteralPath $d)) {
      New-Item -ItemType Directory -Path $d -Force | Out-Null
    }
  }
  foreach ($name in @('inbox','claimed','done','failed','status')) {
    $keep = Join-Path (Join-Path $script:BridgeRoot $name) '.gitkeep'
    if (-not (Test-Path -LiteralPath $keep)) {
      Set-Content -LiteralPath $keep -Value '' -Encoding ASCII
    }
  }
}

function Read-JobFile([string]$path) {
  $raw = Get-Content -LiteralPath $path -Raw -Encoding UTF8
  if ($raw -notmatch '(?s)^---\r?\n(.*?)\r?\n---\r?\n(.*)$') {
    throw ("bad job file (missing frontmatter): " + $path)
  }
  $fmText = $Matches[1]
  $body = $Matches[2]
  $meta = @{}
  foreach ($line in ($fmText -split '\r?\n')) {
    if ($line -match '^\s*$') { continue }
    if ($line -match '^(\w+):\s*(.*)$') {
      $k = $Matches[1]
      $v = $Matches[2].Trim()
      if ($v -eq '' -or $v -eq 'null' -or $v -eq '~') { $v = '' }
      $meta[$k] = $v
    }
  }
  return @{ Meta = $meta; Body = $body; Raw = $raw; Path = $path }
}

function Write-JobFile([hashtable]$meta, [string]$body, [string]$path) {
  $order = @('id','title','status','from','to_role','lane','created','updated','claimed_by','claimed_at','result_summary','artifacts')
  $lines = New-Object System.Collections.ArrayList
  [void]$lines.Add('---')
  $seen = @{}
  foreach ($k in $order) {
    $seen[$k] = $true
    $val = ''
    if ($meta.ContainsKey($k) -and $null -ne $meta[$k]) { $val = [string]$meta[$k] }
    [void]$lines.Add(($k + ': ' + $val))
  }
  foreach ($k in ($meta.Keys | Sort-Object)) {
    if ($seen.ContainsKey($k)) { continue }
    [void]$lines.Add(($k + ': ' + [string]$meta[$k]))
  }
  [void]$lines.Add('---')
  [void]$lines.Add('')
  $bodyText = $body
  if ($null -eq $bodyText) { $bodyText = '' }
  $bodyText = $bodyText -replace '^\r?\n', ''
  $out = ($lines.ToArray() -join "`r`n") + "`r`n" + $bodyText
  if ($out -notmatch '\r?\n$') { $out += "`r`n" }
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText($path, $out, $utf8)
}

function Find-Job([string]$jobId) {
  foreach ($dir in @($script:Inbox, $script:Claimed, $script:Done, $script:Failed)) {
    $p = Join-Path $dir ($jobId + '.md')
    if (Test-Path -LiteralPath $p) { return $p }
  }
  return $null
}

function List-Jobs {
  # ArrayList (not List[object]): PS 5.1 rejects PSCustomObject in List[object].Add
  # with "Argument types do not match".
  $rows = New-Object System.Collections.ArrayList
  $map = @{
    queued  = $script:Inbox
    claimed = $script:Claimed
    done    = $script:Done
    failed  = $script:Failed
  }
  foreach ($st in @('queued','claimed','done','failed')) {
    $dir = $map[$st]
    if (-not (Test-Path -LiteralPath $dir)) { continue }
    Get-ChildItem -LiteralPath $dir -Filter '*.md' -File -ErrorAction SilentlyContinue | ForEach-Object {
      $file = $_
      try {
        $j = Read-JobFile $file.FullName
        $idVal = $j.Meta['id']
        if (-not $idVal) { $idVal = $file.BaseName }
        $stVal = $j.Meta['status']
        if (-not $stVal) { $stVal = $st }
        [void]$rows.Add([pscustomobject]@{
          id       = $idVal
          status   = $stVal
          to_role  = $j.Meta['to_role']
          lane     = $j.Meta['lane']
          title    = $j.Meta['title']
          updated  = $j.Meta['updated']
          path     = $file.FullName
        })
      } catch {
        [void]$rows.Add([pscustomobject]@{
          id = $file.BaseName; status = $st; to_role = ''; lane = ''; title = '(unreadable)'; updated = ''; path = $file.FullName
        })
      }
    }
  }
  return @($rows.ToArray())
}

function Write-Index {
  Ensure-Dirs
  $rows = List-Jobs
  $hbPath = Join-Path $script:StatusDir 'heartbeat.json'
  $hb = $null
  if (Test-Path -LiteralPath $hbPath) {
    try { $hb = Get-Content -LiteralPath $hbPath -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $hb = $null }
  }
  $obj = [ordered]@{
    generated = Get-NowStamp
    root      = $script:BridgeRoot
    counts    = [ordered]@{
      queued  = @($rows | Where-Object { $_.status -eq 'queued' }).Count
      claimed = @($rows | Where-Object { $_.status -eq 'claimed' }).Count
      done    = @($rows | Where-Object { $_.status -eq 'done' }).Count
      failed  = @($rows | Where-Object { $_.status -eq 'failed' }).Count
    }
    heartbeat = $hb
    jobs      = @($rows | Sort-Object status, updated | ForEach-Object {
      [ordered]@{
        id = $_.id; status = $_.status; to_role = $_.to_role; lane = $_.lane
        title = $_.title; updated = $_.updated; path = $_.path
      }
    })
  }
  # PS 5.1: piping [ordered] to ConvertTo-Json throws "Argument types do not match".
  $json = ConvertTo-Json -InputObject $obj -Depth 6
  $out = Join-Path $script:StatusDir 'index.json'
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText($out, $json, $utf8)
  return $out
}

function Action-Init {
  Ensure-Dirs
  Write-Output ("ACP_BRIDGE_ROOT=" + $script:BridgeRoot)
  Write-Output 'OK init'
}

function Action-Enqueue {
  Ensure-Dirs
  if (-not $Id) { throw 'enqueue requires -Id' }
  if ($Id -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') { throw 'bad -Id (use alnum/._- , max 64)' }
  if (-not $Title) { throw 'enqueue requires -Title' }
  if (-not $Role) { throw 'enqueue requires -Role (OpenCode agent name)' }
  $existing = Find-Job $Id
  if ($existing) { throw ("job already exists: " + $existing) }

  $bodyText = $Body
  if ($BodyFile) {
    if (-not (Test-Path -LiteralPath $BodyFile)) { throw ("BodyFile missing: " + $BodyFile) }
    $bodyText = Get-Content -LiteralPath $BodyFile -Raw -Encoding UTF8
  }
  if (-not $bodyText) {
    $bodyText = "# Brief`r`n`r`n(no body provided)`r`n"
  }

  $now = Get-NowStamp
  $meta = @{
    id             = $Id
    title          = $Title
    status         = 'queued'
    from           = 'cursor'
    to_role        = $Role
    lane           = $Lane
    created        = $now
    updated        = $now
    claimed_by     = ''
    claimed_at     = ''
    result_summary = ''
    artifacts      = ''
  }
  $dest = Join-Path $script:Inbox ($Id + '.md')
  Write-JobFile $meta $bodyText $dest
  $null = Write-Index
  Write-Output ("ENQUEUED " + $dest)
}

function Action-Claim {
  Ensure-Dirs
  if (-not $Agent) { throw 'claim requires -Agent (session or worker id)' }
  $candidates = @(Get-ChildItem -LiteralPath $script:Inbox -Filter '*.md' -File -ErrorAction SilentlyContinue | Sort-Object Name)
  if ($Id) {
    $candidates = @($candidates | Where-Object { $_.BaseName -eq $Id })
  }
  foreach ($f in $candidates) {
    $j = Read-JobFile $f.FullName
    if ($Role -and $j.Meta['to_role'] -and ($j.Meta['to_role'] -ne $Role)) { continue }
    $dest = Join-Path $script:Claimed $f.Name
    try {
      [System.IO.File]::Move($f.FullName, $dest)
    } catch {
      # lost the race; try next
      continue
    }
    $j2 = Read-JobFile $dest
    $j2.Meta['status'] = 'claimed'
    $j2.Meta['claimed_by'] = $Agent
    $j2.Meta['claimed_at'] = Get-NowStamp
    $j2.Meta['updated'] = $j2.Meta['claimed_at']
    Write-JobFile $j2.Meta $j2.Body $dest
    $null = Write-Index
    Write-Output ("CLAIMED " + $dest)
    return
  }
  Write-Output 'NO_JOB'
  exit 2
}

function Action-Complete {
  Ensure-Dirs
  if (-not $Id) { throw 'complete requires -Id' }
  $src = Join-Path $script:Claimed ($Id + '.md')
  if (-not (Test-Path -LiteralPath $src)) {
    $alt = Find-Job $Id
    throw ("complete expects job in claimed\; found: " + $(if ($alt) { $alt } else { 'nowhere' }))
  }
  $j = Read-JobFile $src
  $j.Meta['status'] = 'done'
  $j.Meta['updated'] = Get-NowStamp
  $j.Meta['result_summary'] = $Summary
  if ($Artifacts) {
    $parts = @($Artifacts -split '[,;]' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $j.Meta['artifacts'] = ($parts -join '; ')
  }
  $body = $j.Body
  if ($Summary) {
    $body = $body.TrimEnd() + "`r`n`r`n## Result`r`n`r`n" + $Summary + "`r`n"
  }
  $dest = Join-Path $script:Done ($Id + '.md')
  Write-JobFile $j.Meta $body $src
  [System.IO.File]::Move($src, $dest)
  $null = Write-Index
  Write-Output ("DONE " + $dest)
}

function Action-Fail {
  Ensure-Dirs
  if (-not $Id) { throw 'fail requires -Id' }
  if (-not $Reason) { throw 'fail requires -Reason' }
  $src = Join-Path $script:Claimed ($Id + '.md')
  if (-not (Test-Path -LiteralPath $src)) {
    $inbox = Join-Path $script:Inbox ($Id + '.md')
    if (Test-Path -LiteralPath $inbox) { $src = $inbox }
    else { throw ("fail: job not in claimed/inbox: " + $Id) }
  }
  $j = Read-JobFile $src
  $j.Meta['status'] = 'failed'
  $j.Meta['updated'] = Get-NowStamp
  $j.Meta['result_summary'] = $Reason
  $body = $j.Body.TrimEnd() + "`r`n`r`n## Failure`r`n`r`n" + $Reason + "`r`n"
  $dest = Join-Path $script:Failed ($Id + '.md')
  Write-JobFile $j.Meta $body $src
  [System.IO.File]::Move($src, $dest)
  $null = Write-Index
  Write-Output ("FAILED " + $dest)
}

function Action-List {
  Ensure-Dirs
  $rows = List-Jobs
  if ($rows.Count -eq 0) {
    Write-Output '(empty)'
    return
  }
  $rows | Sort-Object status, updated | Format-Table -AutoSize id, status, to_role, lane, title, updated | Out-String | Write-Output
}

function Action-Status {
  $path = Write-Index
  Write-Output ("STATUS " + $path)
  Get-Content -LiteralPath $path -Raw -Encoding UTF8 | Write-Output
}

function Action-Heartbeat {
  Ensure-Dirs
  if (-not $Agent) { throw 'heartbeat requires -Agent' }
  $obj = [ordered]@{
    agent     = $Agent
    role      = $Role
    at        = Get-NowStamp
    bridge    = $script:BridgeRoot
  }
  $path = Join-Path $script:StatusDir 'heartbeat.json'
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText($path, (ConvertTo-Json -InputObject $obj), $utf8)
  $null = Write-Index
  Write-Output ("HEARTBEAT " + $path)
}

function Action-Smoke {
  Ensure-Dirs
  # Clear prior synthetic smoke leftovers so claim cannot pick a stale job.
  foreach ($dir in @($script:Inbox, $script:Claimed, $script:Done, $script:Failed)) {
    Get-ChildItem -LiteralPath $dir -Filter 'SMOKE-*.md' -File -ErrorAction SilentlyContinue | Remove-Item -Force
  }

  $smokeId = 'SMOKE-' + (Get-Date).ToString('yyyyMMdd-HHmmss')
  $agent = 'smoke-cursor-bridge'
  Write-Output ("SMOKE_ID=" + $smokeId)

  & $PSCommandPath -Action enqueue -Id $smokeId -Title 'Bridge smoke test' -Role gap-officer -Lane none -Body "# Smoke`r`n`r`nSynthetic job from AcpBridge -Action smoke.`r`n" -Root $script:BridgeRoot
  if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw 'smoke enqueue failed' }

  & $PSCommandPath -Action heartbeat -Agent $agent -Role gap-officer -Root $script:BridgeRoot

  & $PSCommandPath -Action claim -Agent $agent -Role gap-officer -Id $smokeId -Root $script:BridgeRoot
  if ($LASTEXITCODE -eq 2) { throw 'smoke claim found no job' }

  & $PSCommandPath -Action complete -Id $smokeId -Summary 'Smoke path OK (enqueue/claim/complete/status without live OpenCode).' -Artifacts 'mod\work\acp-bridge\status\index.json' -Root $script:BridgeRoot

  & $PSCommandPath -Action status -Root $script:BridgeRoot | Out-Null

  $donePath = Join-Path $script:Done ($smokeId + '.md')
  if (-not (Test-Path -LiteralPath $donePath)) { throw 'smoke missing done file' }
  $idx = Join-Path $script:StatusDir 'index.json'
  try {
    $idxObj = Get-Content -LiteralPath $idx -Raw -Encoding UTF8 | ConvertFrom-Json
  } catch {
    throw ('smoke: status index unreadable: ' + $_.Exception.Message)
  }
  $hit = @()
  if ($idxObj -and $idxObj.jobs) {
    $hit = @($idxObj.jobs | Where-Object { $_.id -eq $smokeId -and $_.status -eq 'done' })
  }
  if ($hit.Count -lt 1) { throw 'smoke index missing done job' }

  Write-Output 'SMOKE_OK'
  Write-Output ("DONE_FILE=" + $donePath)
  Write-Output 'NOTE: live OpenCode ACP session still required to verify claim-from-ACP-agent and opencode acp stdio on this PC.'
}

switch ($Action) {
  'init'       { Action-Init }
  'enqueue'    { Action-Enqueue }
  'claim'      { Action-Claim }
  'complete'   { Action-Complete }
  'fail'       { Action-Fail }
  'list'       { Action-List }
  'status'     { Action-Status }
  'heartbeat'  { Action-Heartbeat }
  'smoke'      { Action-Smoke }
  default      { throw ("unknown action: " + $Action) }
}
