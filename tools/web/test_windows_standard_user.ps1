param(
    [string]$Directory,
    [switch]$SyntheticFixture,
    [ValidateSet('compat','threaded')][string]$Profile = 'compat',
    [Parameter(Mandatory=$true)][string]$Output
)
# CI only. The owner launcher never provisions an account or changes URLACLs.
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'This disposable-account fixture is restricted to GitHub Actions.' }
if ($SyntheticFixture.IsPresent -eq (-not [string]::IsNullOrEmpty($Directory))) {
    throw 'Choose exactly one of -SyntheticFixture or -Directory.'
}
$principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'The CI fixture parent must be able to provision its disposable standard account.'
}
function Quote-ChildLiteral([string]$Value) { return "'" + $Value.Replace("'","''") + "'" }
function Get-FixtureSha256([string]$Path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $stream = [IO.File]::OpenRead($Path)
    try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','').ToLowerInvariant() }
    finally { $stream.Dispose(); $sha.Dispose() }
}
$outputPath = [IO.Path]::GetFullPath($Output)
$outputStem = [IO.Path]::GetFileNameWithoutExtension($outputPath)
$outputFolder = [IO.Path]::GetDirectoryName($outputPath)
[void][IO.Directory]::CreateDirectory($outputFolder)
$tag = [Guid]::NewGuid().ToString('N')
$userName = 'csweb' + $tag.Substring(0,12)
$work = Join-Path $env:PUBLIC ('CyberSandPreview-' + $tag)
$evidence = Join-Path $work 'evidence'
$temporary = Join-Path $work 'temporary'
$childOutput = Join-Path $evidence ([IO.Path]::GetFileName($outputPath))
$python = (Get-Command python -CommandType Application | Select-Object -First 1).Source
$harness = Join-Path $PSScriptRoot 'test_windows_preview.py'
$net = Join-Path $env:WINDIR 'System32\net.exe'
$plainPassword = [Guid]::NewGuid().ToString('N') + '!aA7-'
$secret = ConvertTo-SecureString $plainPassword -AsPlainText -Force
$created = $false
$process = $null
$stdout = $null
$stderr = $null
$phase = 'prepare owned files'
$result = 1
$receipt = [ordered]@{
    schema = 'cybersand-windows-standard-user-preview-v1'
    status = 'running'
    synthetic_fixture = $SyntheticFixture.IsPresent
    scope = 'Copied payload and standalone transport/refusal harness under an owned temporary standard account. No Godot gameplay or physical owner acceptance.'
    parent_provisions_account = $true
    account_created = $false
    load_user_profile = $false
    urlacl_changed = $false
    preview_elevation_requested = $false
    account_removed = $false
    workspace_removed = $false
}
try {
    [void][IO.Directory]::CreateDirectory($evidence)
    [void][IO.Directory]::CreateDirectory($temporary)
    if ($SyntheticFixture) {
        $prepare = Join-Path $work 'preparation.json'
        & $python $harness --prepare-synthetic-fixture (Join-Path $work 'payload') --profile $Profile --output $prepare
        if ($LASTEXITCODE -ne 0) { throw 'Parent synthetic fixture preparation failed.' }
        $payload = (Get-Content -LiteralPath $prepare -Raw -Encoding UTF8 | ConvertFrom-Json).directory
        [IO.File]::Copy($prepare,(Join-Path $evidence ($outputStem+'-preparation.json')))
    } else {
        $payload = Join-Path $work 'evaluator'
        Copy-Item -LiteralPath ([IO.Path]::GetFullPath($Directory)) -Destination $payload -Recurse -Force
    }
    $copiedHarness = Join-Path $work 'test_windows_preview.py'
    [IO.File]::Copy($harness,$copiedHarness)
    $receipt.harness_sha256 = Get-FixtureSha256 $copiedHarness
    $phase = 'create owned standard account'
    # WinNT ADSI accepts a policy-compliant password before committing a local
    # user, without net.exe's interactive legacy password-length confirmation.
    $machine = [ADSI]('WinNT://' + $env:COMPUTERNAME + ',computer')
    $newUser = $null
    try {
        $newUser = $machine.Children.Add($userName,'user')
        [void]$newUser.Invoke('SetPassword',[object[]]@($plainPassword))
        $newUser.CommitChanges()
        $created = $true
        $receipt.account_created = $true
        [void]$newUser.Invoke('Put',[object[]]@('PasswordExpired',0))
        $newUser.CommitChanges()
    } finally {
        if ($null -ne $newUser) { $newUser.Dispose() }
        $machine.Dispose()
    }
    $account = $env:COMPUTERNAME + '\' + $userName
    $sid = ([Security.Principal.NTAccount]::new($account)).Translate([Security.Principal.SecurityIdentifier]).Value
    $receipt.account_sid = $sid
    $phase = 'verify owned standard-account membership'
    $usersGroup = ([Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')).Translate([Security.Principal.NTAccount]).Value.Split('\')[-1]
    $usersEntry = [ADSI]('WinNT://' + $env:COMPUTERNAME + '/' + $usersGroup + ',group')
    $memberPath = 'WinNT://' + $env:COMPUTERNAME + '/' + $userName
    try {
        $receipt.account_users_member_before = [bool]$usersEntry.psbase.Invoke('IsMember',[object[]]@($memberPath))
        if (-not $receipt.account_users_member_before) {
            [void]$usersEntry.psbase.Invoke('Add',[object[]]@($memberPath))
        }
        $receipt.account_users_member = [bool]$usersEntry.psbase.Invoke('IsMember',[object[]]@($memberPath))
        if (-not $receipt.account_users_member) { throw 'Owned account was not added to builtin Users.' }
    } finally { $usersEntry.Dispose() }
    $entry = [ADSI]('WinNT://' + $env:COMPUTERNAME + '/' + $userName + ',user')
    $groups = @($entry.psbase.Invoke('Groups') | ForEach-Object {
        $_.GetType().InvokeMember('Name',[Reflection.BindingFlags]::GetProperty,$null,$_,$null)
    })
    $entry.Dispose()
    $adminGroup = ([Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')).Translate([Security.Principal.NTAccount]).Value.Split('\')[-1]
    $usersGroup = ([Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')).Translate([Security.Principal.NTAccount]).Value.Split('\')[-1]
    $receipt.account_group_names = @($groups)
    $receipt.expected_users_group = $usersGroup
    $receipt.expected_administrators_group = $adminGroup
    if ($groups -contains $adminGroup -or $groups -notcontains $usersGroup) {
        throw 'Temporary account is not an ordinary Users member outside Administrators.'
    }
    $receipt.account_administrators_member = $false
    $receipt.account_users_member = $true
    $phase = 'grant only the owned fixture directory'
    $icacls = Join-Path $env:WINDIR 'System32\icacls.exe'
    & $icacls $work /grant ('*' + $sid + ':(OI)(CI)M') /T /Q 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not grant the temporary account access to its owned fixture.' }
    $childScript = Join-Path $work 'run-preview.ps1'
    $command = '& ' + (Quote-ChildLiteral $python) + ' -I ' + (Quote-ChildLiteral $copiedHarness) +
        ' --directory ' + (Quote-ChildLiteral $payload) +
        ' --require-standard-user --expected-user-sid ' + (Quote-ChildLiteral $sid) +
        ' --output ' + (Quote-ChildLiteral $childOutput)
    if ($SyntheticFixture) { $command += ' --prepared-synthetic' }
    $lines = @(
        '$ErrorActionPreference = ''Stop'''
        ('$env:TEMP = ' + (Quote-ChildLiteral $temporary))
        ('$env:TMP = ' + (Quote-ChildLiteral $temporary))
        $command
        'exit $LASTEXITCODE'
    )
    [IO.File]::WriteAllLines($childScript,[string[]]$lines,[Text.UTF8Encoding]::new($true))
    $phase = 'execute the standard-user child'
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $start.Arguments = [string]::Format('-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{0}"',$childScript)
    $start.UserName = $userName
    $start.Domain = $env:COMPUTERNAME
    $start.Password = $secret
    $start.LoadUserProfile = $false
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.WorkingDirectory = $work
    $process = [Diagnostics.Process]::Start($start)
    $stdout = $process.StandardOutput.ReadToEndAsync()
    $stderr = $process.StandardError.ReadToEndAsync()
    if (-not $process.WaitForExit(240000)) {
        throw 'Standard-user preview contract exceeded its 240-second wrapper budget.'
    }
    if (-not $stdout.Wait(10000) -or -not $stderr.Wait(10000)) {
        throw 'Standard-user child output pipes did not close within their bounded wait.'
    }
    $capturedOut = $stdout.Result.Replace($plainPassword,'[redacted]')
    $capturedErr = $stderr.Result.Replace($plainPassword,'[redacted]')
    [IO.File]::WriteAllText((Join-Path $evidence ($outputStem+'-child.stdout.log')),$capturedOut)
    [IO.File]::WriteAllText((Join-Path $evidence ($outputStem+'-child.stderr.log')),$capturedErr)
    $receipt.child_exit_code = $process.ExitCode
    if ($process.ExitCode -ne 0) { throw "Standard-user child failed with exit code $($process.ExitCode)." }
    $proof = Get-Content -LiteralPath $childOutput -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($proof.status -cne 'passed' -or $proof.standard_user_required -ne $true) {
        throw 'Standard-user child did not retain a passing token-qualified report.'
    }
    foreach ($identity in @($proof.process_identities.harness,$proof.process_identities.preview)) {
        if ($null -eq $identity -or $identity.user_sid -cne $sid -or
            $identity.token_elevated -isnot [bool] -or $identity.token_elevated -ne $false -or
            $identity.administrators_member -isnot [bool] -or $identity.administrators_member -ne $false) {
            throw 'The actual harness or preview token did not match the owned standard account.'
        }
    }
    $receipt.process_identities = $proof.process_identities
    $receipt.payload_identity = $proof.payload_identity
    $receipt.preview_report = [IO.Path]::GetFileName($outputPath)
    $receipt.preview_checks = $proof.checks.Count
    $receipt.status = 'passed'
    $result = 0
} catch {
    $receipt.status = 'failed'
    $receipt.phase = $phase
    $receipt.error = $_.Exception.GetBaseException().Message.Replace($plainPassword,'[redacted]')
} finally {
    $cleanupErrors = @()
    if ($null -ne $process) {
        try {
            if (-not $process.HasExited) {
                & (Join-Path $env:WINDIR 'System32\taskkill.exe') /PID $process.Id /T /F 2>&1 | Out-Null
                if (-not $process.WaitForExit(10000)) { throw 'Owned standard-user process tree did not stop.' }
            }
            if ($null -ne $stdout -and $stdout.Wait(5000)) {
                [IO.File]::WriteAllText((Join-Path $evidence ($outputStem+'-child.stdout.log')),
                    $stdout.Result.Replace($plainPassword,'[redacted]'))
            }
            if ($null -ne $stderr -and $stderr.Wait(5000)) {
                [IO.File]::WriteAllText((Join-Path $evidence ($outputStem+'-child.stderr.log')),
                    $stderr.Result.Replace($plainPassword,'[redacted]'))
            }
        } catch { $cleanupErrors += $_.Exception.GetBaseException().Message.Replace($plainPassword,'[redacted]') }
        finally { $process.Dispose() }
    }
    try {
        if ([IO.Directory]::Exists($evidence)) {
            foreach ($file in (Get-ChildItem -LiteralPath $evidence -File -Force)) {
                [IO.File]::Copy($file.FullName,(Join-Path $outputFolder $file.Name),$true)
            }
        }
    } catch { $cleanupErrors += $_.Exception.GetBaseException().Message.Replace($plainPassword,'[redacted]') }
    if ($created) {
        try {
            & $net user $userName /delete 2>&1 | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Temporary account removal failed with exit code $LASTEXITCODE." }
            $receipt.account_removed = $true
        } catch { $cleanupErrors += $_.Exception.GetBaseException().Message.Replace($plainPassword,'[redacted]') }
    } else {
        $receipt.account_removed = $true
    }
    try {
        if ([IO.Directory]::Exists($work)) {
            Remove-Item -LiteralPath $work -Recurse -Force
        }
        $receipt.workspace_removed = -not [IO.Directory]::Exists($work)
        if (-not $receipt.workspace_removed) { throw 'Owned fixture directory remains after cleanup.' }
    } catch { $cleanupErrors += $_.Exception.GetBaseException().Message.Replace($plainPassword,'[redacted]') }
    if ($cleanupErrors.Count -gt 0) {
        $receipt.status = 'failed'
        $receipt.cleanup_errors = $cleanupErrors
        $result = 1
    }
    $secret.Dispose()
    $plainPassword = $null
    $receiptPath = [IO.Path]::ChangeExtension($outputPath,'.standard-user.json')
    $json = $receipt | ConvertTo-Json -Depth 12
    [IO.File]::WriteAllText($receiptPath,$json + [Environment]::NewLine,[Text.UTF8Encoding]::new($false))
    Write-Output $json
}
exit $result
