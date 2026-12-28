param([switch]$Gpu)
$ErrorActionPreference = 'Stop'
# All in this one process: starting another PowerShell costs Windows more than any of these readings.
function Read-OptionalMetric {
  param([scriptblock]$Query)
  # Windows PowerShell writes "no output" as {} in JSON, so nothing has to become a real null.
  $value = try { & $Query } catch { $null }
  if ($null -eq $value) { return $null }
  $value
}
$o = Get-CimInstance Win32_OperatingSystem -OperationTimeoutSec 2
$p = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -OperationTimeoutSec 2
if ($null -eq $p) { throw 'Windows CPU counter unavailable' }
$n = Read-OptionalMetric {
  $adapters = @([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
    Where-Object { $_.OperationalStatus -eq 'Up' -and $_.NetworkInterfaceType -notin 'Loopback', 'Tunnel' })
  if ($adapters.Count -eq 0) { throw 'Windows network counters unavailable' }
  $stats = @($adapters | ForEach-Object { $_.GetIPStatistics() })
  @{
    received = [long](($stats | Measure-Object BytesReceived -Sum).Sum)
    sent = [long](($stats | Measure-Object BytesSent -Sum).Sum)
  }
}
# Like Task Manager: the busiest engine type, summed over processes. Only asked when Windows has the card.
$load = $null
if ($Gpu) {
  $load = Read-OptionalMetric {
    $engines = @(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -OperationTimeoutSec 2)
    if ($engines.Count -gt 0) {
      $busiest = ($engines | Group-Object { ($_.Name -split 'engtype_')[-1] } |
        ForEach-Object { ($_.Group | Measure-Object UtilizationPercentage -Sum).Sum } | Measure-Object -Maximum).Maximum
      [Math]::Min(100, [double]$busiest)
    }
  }
}
# The mark Windows Update leaves; asking its own interface can start the whole service.
$rebootRequired = Read-OptionalMetric { Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired' }
@{
  cpuPercent = [double]$p.PercentProcessorTime
  gpuPercent = $load
  memoryTotalBytes = [long]$o.TotalVisibleMemorySize * 1024
  memoryUsedBytes = ([long]$o.TotalVisibleMemorySize - [long]$o.FreePhysicalMemory) * 1024
  uptimeSeconds = [long]((Get-Date) - $o.LastBootUpTime).TotalSeconds
  bootedAt = $o.LastBootUpTime.ToUniversalTime().ToString('o')
  networkReceivedBytes = if ($null -ne $n) { $n.received } else { $null }
  networkSentBytes = if ($null -ne $n) { $n.sent } else { $null }
  processCount = [int]$o.NumberOfProcesses
  rebootRequired = $rebootRequired
} | ConvertTo-Json -Compress
