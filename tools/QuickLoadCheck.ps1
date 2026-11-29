# QuickLoadCheck.ps1 - launch for N seconds with a given -mod, then report whether the
# INI load succeeded, by reading ReleaseCrashInfo.txt (which this build writes on DEBUG_CRASH).
param(
  [string]$Tag='qlc',
  [string]$ModName='UkraineMod',
  [int]$Seconds=30
)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$ud='C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease|Out-Null
$lease=Wait-GameLease -TimeoutSec 900 -Label "QuickLoad$Tag"
'lease'

$info = Join-Path $ud 'ReleaseCrashInfo.txt'
$prev = Join-Path $ud 'ReleaseCrashInfoPrev.txt'
if(Test-Path $info){ Remove-Item $info -Force -ErrorAction SilentlyContinue }

$proc=$null
try{
  $a=@('-quickstart','-nologo','-mod',$ModName,'-noaudio','-novideo','-win','-noShellAnim')
  "args: -quickstart -nologo -mod $ModName -noaudio -novideo -win -noShellAnim"
  $t0=Get-Date
  $proc=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"
  while(((Get-Date)-$t0).TotalSeconds -lt $Seconds){
    Start-Sleep -Milliseconds 700
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){
      "PROCESS EXITED at $([math]::Round(((Get-Date)-$t0).TotalSeconds,1))s"
      break
    }
  }
  $alive = [bool](Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)
  if($alive){ "STILL RUNNING after ${Seconds}s" }
} finally {
  if($proc){Get-Process Generals -ErrorAction SilentlyContinue|Where-Object{$_.Id -eq $proc.Id}|Stop-Process -Force -ErrorAction SilentlyContinue}
  Start-Sleep -Milliseconds 600
  "=== ReleaseCrashInfo.txt ==="
  if(Test-Path $info){ Get-Content $info -Raw } else { "(none written)" }
  Release-GameLease $lease
}
