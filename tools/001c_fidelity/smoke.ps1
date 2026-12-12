param([Parameter(Mandatory=$true)][string]$Package,[Parameter(Mandatory=$true)][string]$Evidence,[Parameter(Mandatory=$true)][string]$Source,[Parameter(Mandatory=$true)][string]$ManifestHash)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=(Resolve-Path -LiteralPath $Package).Path
if(Test-Path -LiteralPath $Evidence){throw 'Evidence path must be new'}
$e=[IO.Path]::GetFullPath($Evidence)
[IO.Directory]::CreateDirectory($e)|Out-Null
$cwd=Join-Path $e 'Unrelated working directory'
[IO.Directory]::CreateDirectory($cwd)|Out-Null
$m=Get-Content -LiteralPath (Join-Path $root 'candidate-manifest.json') -Raw | ConvertFrom-Json
if($m.source_commit -cne $Source){throw 'Source mismatch'}
$launcher=Join-Path $root 'Open Workbench.cmd'
$gui=Join-Path $root 'Godot_v4.7-stable_win64.exe'
$std=Join-Path $e 'launcher.stdout.log'
$err=Join-Path $e 'launcher.stderr.log'
$record=[ordered]@{source=$Source;package=$root;launcher=$launcher;launch_cwd=$cwd;native_sha256=$m.native_sha256;modules=@();gui_pid=$null;gui_exit=$null;gui_observer_exit=$null;gui_waited_naturally=$false;gui_exit_source=$null;launcher_exit=$null;success=$false}
$cmd=$null;$child=$null;$heldHandle=$null
try {
  & (Join-Path $root 'tools/acceptance/gentek80_owner.ps1') -Action VerifyPayload -PackagePath $root -ExpectedSource $Source -ExpectedManifestSha256 $ManifestHash
  $cmd=Start-Process -FilePath $env:ComSpec -ArgumentList @('/d','/s','/c',('""'+$launcher+'""')) -WorkingDirectory $cwd -RedirectStandardOutput $std -RedirectStandardError $err -PassThru
  $deadline=[DateTime]::UtcNow.AddMinutes(8)
  while([DateTime]::UtcNow -lt $deadline){
    $cmd.Refresh()
    if($cmd.HasExited){throw "Launcher exited before GUI readiness: $($cmd.ExitCode)"}
    $log=if(Test-Path -LiteralPath $std){Get-Content -LiteralPath $std -Raw}else{''}
    if($log -match 'PACKAGED WORKBENCH STARTED: PID=(\d+)'){
      try{$child=[Diagnostics.Process]::GetProcessById([int]$Matches[1])}catch{$child=$null}
      if($child){
        $child.Refresh()
        if($child.Path -ine $gui){throw 'Launcher PID did not resolve to bundled GUI'}
        if($child.MainWindowHandle -ne [IntPtr]::Zero -and $child.Responding){
          try{$mods=@($child.Modules | Where-Object {$_.ModuleName -in @('cybersand_native.windows.x86_64.dll','libgodot_rapier.windows.x86_64-pc-windows-msvc.dll')})}catch{$mods=@()}
          if($mods.Count -eq 2){
            # Hold the actual process handle while it is alive; do not reacquire after exit.
            $heldHandle=$child.SafeHandle
            if($heldHandle.IsInvalid -or $heldHandle.IsClosed){throw 'Could not retain GUI process handle'}
            $record.gui_pid=$child.Id
            $record.window_title=$child.MainWindowTitle
            $command=(Get-CimInstance Win32_Process -Filter ("ProcessId="+$child.Id)).CommandLine
            if($command -notmatch '(^|\s)--workbench(\s|$)' -or $command -notmatch '(^|\s)--claude-fast-lip(\s|$)'){throw 'Actual bundled GUI did not receive both Claude launch arguments'}
            $record.gui_command_line=$command
            foreach($mod in $mods){
              $actual=(Get-FileHash -LiteralPath $mod.FileName -Algorithm SHA256).Hash.ToLowerInvariant()
              $key=if($mod.ModuleName -eq 'cybersand_native.windows.x86_64.dll'){'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll'}else{'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'}
              if($actual -cne $m.files_sha256.PSObject.Properties[$key].Value){throw 'Actual loaded module differs from package manifest'}
              $record.modules+=@{name=$mod.ModuleName;path=$mod.FileName;sha256=$actual}
            }
            break
          }
        }
      }
    }
    Start-Sleep -Milliseconds 500
  }
  if($record.modules.Count -ne 2){throw 'No responsive bundled GUI with both matching native modules before deadline'}
  if(-not $child.CloseMainWindow()){throw 'GUI did not accept ordinary close request'}
  if(-not $child.WaitForExit(120000)){throw 'GUI did not close naturally'}
  $record.gui_waited_naturally=$true
  # The previous run's separate Get-Process observer lost ExitCode after exit.
  # The launcher owns the actual child Process and logs its result after WaitForExit.
  # Require natural termination, same-PID terminal receipt and zero launcher status.
  # A separately available observer code must agree; a null observer is recorded.
  try{$record.gui_observer_exit=$child.ExitCode}catch{$record.gui_observer_exit=$null}
  if(-not $cmd.WaitForExit(180000)){throw 'Launcher did not complete natural cleanup'}
  $record.launcher_exit=$cmd.ExitCode
  if($null -eq $record.launcher_exit -or $record.launcher_exit -ne 0){throw 'Launcher did not return zero'}
  $terminal=@([regex]::Matches((Get-Content -LiteralPath $std -Raw),'PACKAGED WORKBENCH EXITED: PID=(\d+); exit=(-?\d+)'))
  if($terminal.Count -ne 1 -or [int]$terminal[0].Groups[1].Value -ne $record.gui_pid){throw 'Missing or ambiguous matching GUI terminal receipt'}
  $record.gui_exit=[int]$terminal[0].Groups[2].Value
  $record.gui_exit_source='original launcher-owned Process.WaitForExit/ExitCode, exact observed PID'
  if($record.gui_exit -ne 0){throw 'GUI exited nonzero'}
  if($null -ne $record.gui_observer_exit -and $record.gui_observer_exit -ne $record.gui_exit){throw 'Observer exit disagrees with actual launcher-owned child result'}
  & (Join-Path $root 'tools/acceptance/gentek80_owner.ps1') -Action VerifyPayload -PackagePath $root -ExpectedSource $Source -ExpectedManifestSha256 $ManifestHash
  $record.success=$true
} finally {
  # Cleanup is a failure path only and is never counted as natural exit.
  if(-not $record.success){
    if($child -and -not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}
    if($cmd -and -not $cmd.HasExited){Stop-Process -Id $cmd.Id -Force -ErrorAction SilentlyContinue}
  }
  $record | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $e 'launcher-receipt.json') -Encoding UTF8
}
