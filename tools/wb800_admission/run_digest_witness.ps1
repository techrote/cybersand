# WB800 cross-runtime digest witness runner (Windows PowerShell).
#
#   .\tools\wb800_admission\run_digest_witness.ps1 -Godot C:\Tools\Godot\Godot_v4.7-stable_win64_console.exe `
#       -Baseline <dir-with-B-dll> -Candidate <dir-with-C-dll> -Out <evidence-dir>
#
# Copies digest_witness.gd into this checkout's godot/tests temporarily, runs it
# headless once per DLL, restores the committed DLL and removes the script, then
# diffs the DIGEST lines. Exit code 0 only if both runs complete and every line
# (receipt fields, receipt/policy hashes, physical hashes before and after ticks)
# is identical. Runtime-provenance values are deliberately not printed.
param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [Parameter(Mandatory = $true)][string]$Baseline,
    [Parameter(Mandatory = $true)][string]$Candidate,
    [Parameter(Mandatory = $true)][string]$Out
)
$ErrorActionPreference = "Stop"
$repo = (git rev-parse --show-toplevel).Trim()
$dll = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
$script = Join-Path $repo "godot/tests/zz_wb800_digest_witness.gd"
New-Item -ItemType Directory -Force $Out | Out-Null
Copy-Item (Join-Path $PSScriptRoot "digest_witness.gd") $script -Force
$lines = @{}
try {
    foreach ($arm in @(@("B", $Baseline), @("C", $Candidate))) {
        Copy-Item (Join-Path $arm[1] "cybersand_native.windows.x86_64.dll") (Join-Path $repo $dll) -Force
        $sha = (Get-FileHash (Join-Path $repo $dll) -Algorithm SHA256).Hash.ToLower()
        $log = Join-Path $Out "digest-witness-$($arm[0]).log"
        cmd /c "`"$Godot`" --headless --path `"$repo\godot`" --script res://tests/zz_wb800_digest_witness.gd > `"$log`" 2>&1"
        $lines[$arm[0]] = @(Select-String -Path $log -Pattern "^DIGEST" | ForEach-Object { $_.Line })
        "$($arm[0]) dll=$sha rc=$LASTEXITCODE digest_lines=$($lines[$arm[0]].Count)"
    }
}
finally {
    Remove-Item $script, "$script.uid" -Force -ErrorAction SilentlyContinue
    git -C $repo checkout -- $dll
}
$lines["C"] | Set-Content -Encoding utf8 (Join-Path $Out "digest-witness-lines.txt")
$diff = Compare-Object $lines["B"] $lines["C"]
$complete = ($lines["B"] -contains "DIGEST done") -and ($lines["C"] -contains "DIGEST done")
if ($complete -and $null -eq $diff) { "IDENTICAL: $($lines['C'].Count) lines"; exit 0 }
$diff | Format-Table -AutoSize | Out-String | Write-Output
"DIFFERENT or incomplete"; exit 1
