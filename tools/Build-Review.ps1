# Build-Review.ps1 - generate the FOR REVIEW html pages (concept lab 005 + 006)
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$outDir = Join-Path $root 'FOR REVIEW'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

function Parse-Proposals([string]$path) {
  $lines = [System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::UTF8)
  $props = @(); $cur = $null; $area = ''
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^## AREA (\d+) - (.+)$') { if ($cur) { $props += $cur; $cur = $null }; $area = $matches[1] + ' · ' + $matches[2]; continue }
    if ($lines[$i] -match '^### ([0-9A]+\.[0-9]+)\s+(.*)$') {
      if ($cur) { $props += $cur }
      $cur = [pscustomobject]@{ Num = $matches[1]; Title = $matches[2]; Area = $area; Body = @() }
      continue
    }
    if ($lines[$i] -match '^## ') { if ($cur) { $props += $cur; $cur = $null }; continue }
    if ($cur) { $cur.Body += $lines[$i] }
  }
  if ($cur) { $props += $cur }
  return ,$props
}

function Md-ToHtml([string]$s) {
  $t = [System.Net.WebUtility]::HtmlEncode($s)
  $t = $t -replace '`([^`]+)`', '<code>$1</code>'
  $t = $t -replace '\*\*([^*]+)\*\*', '<strong>$1</strong>'
  $t = $t -replace '\[([^\]]+)\]\(([^)]+)\)', '<a href="$2" target="_blank">$1</a>'
  return $t
}

function Render-Set([string]$path, [string]$slug, [string]$label, [string]$intro, [string]$key) {
  $props = Parse-Proposals $path
  $sb = New-Object System.Text.StringBuilder
  $n = 0
  foreach ($p in $props) {
    $n++
    $isTop = $p.Title -match 'Top 5'
    $isFlagged = $p.Title -match 'FLAGGED|flagged|recommend cut|cut candidate|taste decision'
    $title = $p.Title
    $title = $title -replace '`?\((Top 5[^)]*)\)`?','($1)'
    $title = $title -replace '\s*\?\s*\(',' ('
    $title = $title -replace '\*\(([^)]*)\)\*','— $1'
    $title = $title.Trim()

    $body = New-Object System.Text.StringBuilder
    $inList = $false
    foreach ($b in $p.Body) {
      $line = $b.TrimEnd()
      if ($line.Trim() -eq '') { if ($inList) { [void]$body.AppendLine('</ul>'); $inList = $false }; continue }
      if ($line -match '^\s*[-*]\s+(.*)$') {
        if (-not $inList) { [void]$body.AppendLine('<ul>'); $inList = $true }
        [void]$body.AppendLine('<li>' + (Md-ToHtml $matches[1]) + '</li>')
        continue
      }
      if ($inList) { [void]$body.AppendLine('</ul>'); $inList = $false }
      [void]$body.AppendLine('<p>' + (Md-ToHtml $line.Trim()) + '</p>')
    }
    if ($inList) { [void]$body.AppendLine('</ul>') }

    $search = (($p.Num + ' ' + $title + ' ' + $p.Area + ' ' + ($p.Body -join ' ')).ToLower() -replace '["<>]','')
    [void]$sb.AppendLine('<article class="card" data-top="' + $(if($isTop){1}else{0}) + '" data-flagged="' + $(if($isFlagged){1}else{0}) + '" data-search="' + $search + '">')
    [void]$sb.AppendLine('  <div class="area">' + (Md-ToHtml $p.Area) + '</div>')
    [void]$sb.AppendLine('  <h3>' + (Md-ToHtml $p.Num) + ' — ' + (Md-ToHtml $title) + '</h3>')
    [void]$sb.AppendLine('  <div class="meta">')
    if ($isTop) { [void]$sb.AppendLine('    <span class="tag top">TOP 5</span>') }
    if ($isFlagged) { [void]$sb.AppendLine('    <span class="tag warn">NEEDS YOUR CALL</span>') }
    [void]$sb.AppendLine('  </div>')
    [void]$sb.Append($body.ToString())
    [void]$sb.AppendLine('  <div class="decide" data-id="' + $key + '-' + $p.Num + '">')
    [void]$sb.AppendLine('    <button class="yes"   onclick="mark(this,''yes'')">Yes — build it</button>')
    [void]$sb.AppendLine('    <button class="maybe" onclick="mark(this,''maybe'')">Maybe</button>')
    [void]$sb.AppendLine('    <button class="no"    onclick="mark(this,''no'')">No</button>')
    [void]$sb.AppendLine('  </div>')
    [void]$sb.AppendLine('</article>')
  }
  return @{ Html = $sb.ToString(); Count = $n }
}

function Page([string]$title, [string]$subtitle, [string]$tabsHtml, [string]$bodyHtml, [string]$storeKey) {
  return @"
<!DOCTYPE html>
<html lang="en"><head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$title</title>
<style>
  :root { --blue:#005BBB; --yellow:#FFD500; --ink:#12161c; --muted:#6b7684; --line:#e2e6ea; --bg:#f6f8fa; }
  * { box-sizing: border-box; }
  body { margin:0; font:16px/1.55 -apple-system,"Segoe UI",Roboto,sans-serif; color:var(--ink); background:var(--bg); }
  header { background:linear-gradient(180deg,#0b1a2b,#132b46); color:#fff; padding:26px 32px 20px; border-bottom:4px solid var(--yellow); }
  header h1 { margin:0 0 6px; font-size:25px; }
  header p { margin:0; color:#b9c6d6; font-size:14.5px; max-width:920px; }
  .flag { display:inline-block; width:34px; height:22px; vertical-align:-3px; margin-right:10px; border:1px solid #ffffff33;
          background:linear-gradient(180deg,var(--blue) 50%,var(--yellow) 50%); }
  main { max-width:1080px; margin:0 auto; padding:22px 20px 90px; }
  .tabs { display:flex; gap:8px; margin:0 0 18px; flex-wrap:wrap; }
  .tab { font:inherit; font-size:14.5px; padding:9px 16px; border-radius:10px; border:1px solid var(--line); background:#fff; cursor:pointer; }
  .tab.on { background:var(--blue); color:#fff; border-color:var(--blue); }
  .toolbar { display:flex; gap:10px; flex-wrap:wrap; align-items:center; margin:0 0 18px; }
  .toolbar input { flex:1 1 240px; padding:9px 12px; border:1px solid var(--line); border-radius:9px; font-size:14.5px; background:#fff; }
  .chip { font-size:12.5px; padding:6px 11px; border-radius:999px; background:#fff; border:1px solid var(--line); cursor:pointer; user-select:none; }
  .chip.on { background:var(--blue); color:#fff; border-color:var(--blue); }
  .card { background:#fff; border:1px solid var(--line); border-radius:14px; padding:20px 22px; margin:0 0 16px; box-shadow:0 1px 2px rgba(16,24,40,.04); }
  .card h3 { margin:0 0 4px; font-size:19px; }
  .card .area { font-size:12.5px; letter-spacing:.06em; text-transform:uppercase; color:var(--muted); margin-bottom:6px; }
  .meta { display:flex; gap:8px; flex-wrap:wrap; margin:10px 0 14px; }
  .tag { font-size:12px; padding:3px 9px; border-radius:999px; background:#eef3f8; color:#24486e; }
  .tag.top { background:#fff4cc; color:#7a5c00; }
  .tag.warn { background:#ffe8e8; color:#8d1d1d; }
  .card p, .card li { font-size:15px; }
  .card ul { margin:8px 0 8px 20px; padding:0; }
  .card code { background:#f1f4f7; padding:1px 5px; border-radius:5px; font-size:13.5px; }
  .card a { color:var(--blue); }
  .decide { margin-top:16px; padding-top:14px; border-top:1px dashed var(--line); display:flex; gap:8px; flex-wrap:wrap; }
  .decide button { font:inherit; font-size:14px; padding:8px 14px; border-radius:9px; border:1px solid var(--line); background:#fff; cursor:pointer; }
  .decide button.yes { border-color:#0a7d3c; color:#0a7d3c; }
  .decide button.no  { border-color:#a63636; color:#a63636; }
  .decide button.maybe { border-color:#9a7b00; color:#7a5c00; }
  .decide button.sel { color:#fff; }
  .decide button.yes.sel { background:#0a7d3c; }
  .decide button.no.sel { background:#a63636; }
  .decide button.maybe.sel { background:#9a7b00; }
  .export { position:fixed; bottom:18px; right:18px; z-index:9; background:var(--blue); color:#fff; border:none;
            font:600 14px/1 inherit; padding:13px 18px; border-radius:12px; cursor:pointer; box-shadow:0 6px 20px rgba(0,91,187,.35); }
  .empty { color:var(--muted); padding:28px; text-align:center; }
</style>
</head><body>
<header>
  <h1><span class="flag"></span>$title</h1>
  <p>$subtitle</p>
</header>
<main>
  $tabsHtml
  <div class="toolbar">
    <input id="q" placeholder="Filter by name, area, or keyword…" oninput="filterCards()">
    <span class="chip on" data-f="all" onclick="setFilter(this)">All</span>
    <span class="chip" data-f="top" onclick="setFilter(this)">Top 5</span>
    <span class="chip" data-f="flagged" onclick="setFilter(this)">Needs your call</span>
    <span class="chip" data-f="new" onclick="setFilter(this)">Undecided</span>
  </div>
  $bodyHtml
  <div class="empty" id="none" style="display:none">Nothing matches that filter.</div>
</main>
<button class="export" onclick="exportChoices()">Export my choices</button>
<script>
  const KEY = '$storeKey';
  const state = JSON.parse(localStorage.getItem(KEY) || '{}');
  function paint(){
    document.querySelectorAll('.decide').forEach(d => {
      d.querySelectorAll('button').forEach(b => b.classList.remove('sel'));
      if (state[d.dataset.id]) { const b = d.querySelector('button.' + state[d.dataset.id]); if (b) b.classList.add('sel'); }
    });
  }
  function mark(btn, choice){
    const d = btn.closest('.decide');
    state[d.dataset.id] = choice;
    localStorage.setItem(KEY, JSON.stringify(state));
    paint();
  }
  function filterCards(){
    const q = (document.getElementById('q').value || '').toLowerCase().trim();
    const f = document.querySelector('.chip.on').dataset.f;
    let shown = 0;
    document.querySelectorAll('.card').forEach(c => {
      let ok = !q || c.dataset.search.includes(q);
      if (ok && f === 'top') ok = c.dataset.top === '1';
      if (ok && f === 'flagged') ok = c.dataset.flagged === '1';
      if (ok && f === 'new') ok = !state[c.querySelector('.decide').dataset.id];
      c.style.display = ok ? '' : 'none';
      if (ok) shown++;
    });
    document.getElementById('none').style.display = shown ? 'none' : '';
  }
  function setFilter(el){
    document.querySelectorAll('.chip').forEach(c => c.classList.remove('on'));
    el.classList.add('on'); filterCards();
  }
  function showSet(el, which){
    document.querySelectorAll('.tab').forEach(t => t.classList.remove('on'));
    el.classList.add('on');
    document.querySelectorAll('.set').forEach(s => s.style.display = (s.dataset.set === which ? '' : 'none'));
    filterCards();
  }
  function exportChoices(){
    const order = Array.from(document.querySelectorAll('.decide')).map(d => d.dataset.id);
    const lines = order.filter(id => state[id]).map(id => {
      const card = document.querySelector('.decide[data-id="' + id + '"]').closest('.card');
      const t = card.querySelector('h3').textContent.trim();
      return id.padEnd(10) + state[id].toUpperCase().padEnd(6) + t;
    });
    if (!lines.length) { alert('No choices marked yet.'); return; }
    const text = 'MY REVIEW CHOICES\n' + lines.join('\n');
    navigator.clipboard.writeText(text).then(
      () => alert('Copied — paste into chat.\n\n' + text),
      () => { prompt('Copy this:', text); });
  }
  paint(); filterCards();
</script>
</body></html>
"@
}

# ---- build both sets ----
$set5 = Render-Set (Join-Path $root 'mod\work\CONCEPT-LAB-005.md') 'c5' 'Crop 005' '' 'ukrmod-review-005'
$set6 = Render-Set (Join-Path $root 'mod\work\CONCEPT-LAB-006.md') 'c6' 'Crop 006' '' 'ukrmod-review-006'

$body = "<div class='set' data-set='c5'>$($set5.Html)</div><div class='set' data-set='c6' style='display:none'>$($set6.Html)</div>"
$tabs = @"
<div class="tabs">
  <button class="tab on" onclick="showSet(this,'c5')">Crop 005 — $($set5.Count) proposals</button>
  <button class="tab" onclick="showSet(this,'c6')">Crop 006 — $($set6.Count) new proposals (head-turn first)</button>
</div>
"@

$page = Page 'UkraineMod — FOR REVIEW' 'Concept Lab crops 005 and 006, sourced from reporting on the war. Mark each Yes / Maybe / No, then Export and paste into chat. Nothing is built until you say yes.' $tabs $body 'ukrmod-review-combined'
$outFile = Join-Path $outDir 'concept-lab-review.html'
[System.IO.File]::WriteAllText($outFile, $page, [System.Text.UTF8Encoding]::new($false))
'wrote: ' + $outFile
'   crop 005 cards: ' + $set5.Count
'   crop 006 cards: ' + $set6.Count
'   size: ' + [math]::Round((Get-Item $outFile).Length/1KB) + ' KB'
