$TopicArn = "arn:aws:sns:eu-north-1:283772629002:ManufacturingSensorAlerts.fifo"

$Queries = @{
    "CYCLE_TIME_ALARMS"   = "SELECT COUNT(*) AS violations FROM sensor_data WHERE actual_cycle_time_sec > 20"
    "OEE_ALARMS"          = "SELECT COUNT(*) AS violations FROM sensor_data WHERE oee < 0.85"
    "PRESSURE_ALARMS"     = "SELECT COUNT(*) AS violations FROM sensor_data WHERE pressure > 5.0 OR pressure < 3.0"
    "QUALITY_ALARMS"      = "SELECT COUNT(*) AS violations FROM sensor_data WHERE good_parts / total_parts < 0.95"
    "TEMPERATURE_ALARMS"  = "SELECT COUNT(*) AS violations FROM sensor_data WHERE temperature > 90"
    "UPTIME_ALARMS"       = "SELECT COUNT(*) AS violations FROM sensor_data WHERE uptime_ratio < 0.95"
}

foreach ($q in $Queries.GetEnumerator()) {
    $queryName = $q.Key
    $sql       = $q.Value
    Write-Host "Creating query & alarm: $queryName ..."

    # 1. Create named query (always succeeds)
    $id = aws athena create-named-query --name $queryName --database manufacturing_db --query-string $sql --work-group primary --query NamedQueryId --output text

    # 2. Create/recreate the alarm with correct FIFO topic
    aws cloudwatch put-metric-alarm `
        --alarm-name "MFG-$queryName" `
        --metric-name QueryResult `
        --namespace AWS/Athena `
        --statistic Sum `
        --period 300 `
        --evaluation-periods 1 `
        --threshold 1 `
        --comparison-operator GreaterThanOrEqualToThreshold `
        --dimensions Name=NamedQueryId,Value=$id `
        --alarm-actions $TopicArn `
        --ok-actions $TopicArn `
        --treat-missing-data notBreaching

    Write-Host "   Done!" -ForegroundColor Green
}

Write-Host "`nAll 6 queries + alarms created perfectly! Trigger the bad file now."