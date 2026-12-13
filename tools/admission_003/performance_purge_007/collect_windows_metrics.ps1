param([Parameter(Mandatory=$true)][string]$Output)
$ErrorActionPreference = 'Stop'
$stopFile = Join-Path $Output 'metrics.stop'
$pidFile = Join-Path $Output 'process-id.txt'
$records = Join-Path $Output 'host-samples.jsonl'
$gpuCommand = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
$previousCpu = $null
$previousTime = $null
$clock = [Diagnostics.Stopwatch]::StartNew()
while (-not (Test-Path $stopFile) -and $clock.Elapsed.TotalSeconds -lt 1200) {
    $began = $clock.Elapsed.TotalSeconds
    $row = [ordered]@{ timestamp_utc = (Get-Date).ToUniversalTime().ToString('o');
        sample_seconds = $began; process_observed = $false; gpu_scope = 'whole NVIDIA adapter, not process GPU execution' }
    if (Test-Path $pidFile) {
        $observedId = 0
        if ([int]::TryParse((Get-Content $pidFile -Raw).Trim(), [ref]$observedId)) {
            try {
                $process = [Diagnostics.Process]::GetProcessById($observedId)
                $process.Refresh()
                $cpu = $process.TotalProcessorTime.TotalSeconds
                $row.process_observed = $true
                $row.process_id = $observedId
                $row.process_cpu_seconds = $cpu
                $row.working_set_bytes = $process.WorkingSet64
                $row.private_memory_bytes = $process.PrivateMemorySize64
                $row.threads = $process.Threads.Count
                $row.handles = $process.HandleCount
                if ($null -ne $previousTime -and $began -gt $previousTime) {
                    $row.cpu_core_equivalents = ($cpu - $previousCpu) / ($began - $previousTime)
                    $row.machine_cpu_percent = 100.0 * $row.cpu_core_equivalents / [Environment]::ProcessorCount
                }
                $previousTime = $began
                $previousCpu = $cpu
            } catch { $row.process_error = $_.Exception.Message }
        }
    }
    if ($gpuCommand) {
        try {
            $gpu = & $gpuCommand.Source --query-gpu=index,name,utilization.gpu,utilization.memory,memory.used,memory.total,temperature.gpu --format=csv,noheader,nounits 2>&1
            $row.nvidia_smi_returncode = $LASTEXITCODE
            $row.nvidia_smi_csv = @($gpu | ForEach-Object { [string]$_ })
            $row.gpu_columns = @('index','name','utilization.gpu_percent','utilization.memory_percent','memory.used_MiB','memory.total_MiB','temperature.gpu_C')
        } catch { $row.gpu_error = $_.Exception.Message }
    } else { $row.gpu_unavailable = 'nvidia-smi is not installed; no GPU utilization or video-memory claim' }
    $row.collector_elapsed_seconds = $clock.Elapsed.TotalSeconds - $began
    $row | ConvertTo-Json -Depth 5 -Compress | Add-Content -Path $records -Encoding utf8
    Start-Sleep -Milliseconds 1000
}
