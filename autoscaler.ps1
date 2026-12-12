$Service = "web"
$MinReplicas = 2
$MaxReplicas = 6
$ScaleUpCpu = 50.0     # Scale up if avg CPU > 50%
$ScaleDownCpu = 20.0   # Scale down if avg CPU < 20%
$Cooldown = 20         # Seconds to wait after scaling (prevents flapping)
$LastScaleTime = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - $Cooldown

Write-Host "Starting Docker Compose Autoscaler for service '$Service' (Min: $MinReplicas, Max: $MaxReplicas)..." -ForegroundColor Cyan

while ($true) {
    $CurrentTime = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $ContainerIds = @(docker compose ps -q $Service | Where-Object { $_ -ne "" })
    $CurrentReplicas = $ContainerIds.Count

    if ($CurrentReplicas -eq 0) {
        Write-Host "No running containers found for $Service. Waiting..." -ForegroundColor Yellow
        Start-Sleep -Seconds 5
        continue
    }

    # Get CPU % for all active web replicas
    $CpuStats = docker stats --no-stream --format "{{.CPUPerc}}" $ContainerIds
    $TotalCpu = 0.0
    $Count = 0

    foreach ($Line in $CpuStats) {
        $CleanVal = $Line -replace '%', ''
        if ($CleanVal -match '^[0-9.]+$') {
            $TotalCpu += [double]$CleanVal
            $Count++
        }
    }

    $AvgCpu = if ($Count -gt 0) { [math]::Round($TotalCpu / $Count, 2) } else { 0.0 }
    $TimeSinceScale = $CurrentTime - $LastScaleTime
    $CooldownRemaining = [math]::Max(0, $Cooldown - $TimeSinceScale)
    $Timestamp = Get-Date -Format "HH:mm:ss"

    Write-Host "[$Timestamp] Replicas: $CurrentReplicas | Avg CPU: $AvgCpu% | Cooldown remaining: ${CooldownRemaining}s"

    if ($TimeSinceScale -ge $Cooldown) {
        if ($AvgCpu -gt $ScaleUpCpu -and $CurrentReplicas -lt $MaxReplicas) {
            $NewReplicas = $CurrentReplicas + 1
            Write-Host ">>> HIGH LOAD ($AvgCpu% > $ScaleUpCpu%). Scaling UP to $NewReplicas replicas..." -ForegroundColor Green
            docker compose up -d --scale "$Service=$NewReplicas" --no-recreate
            $LastScaleTime = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        }
        elseif ($AvgCpu -lt $ScaleDownCpu -and $CurrentReplicas -gt $MinReplicas) {
            $NewReplicas = $CurrentReplicas - 1
            Write-Host ">>> LOW LOAD ($AvgCpu% < $ScaleDownCpu%). Scaling DOWN to $NewReplicas replicas..." -ForegroundColor Yellow
            docker compose up -d --scale "$Service=$NewReplicas" --no-recreate
            $LastScaleTime = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        }
    }

    Start-Sleep -Seconds 5
}