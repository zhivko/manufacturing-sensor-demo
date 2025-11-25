# aws_query_REALLY_WORKS.ps1   ←  THIS ONE ACTUALLY WORKS
$Query = "SELECT timestamp, batch_id, temperature, pressure, uptime_ratio, actual_cycle_time_sec, good_parts, total_parts, oee FROM manufacturing_db.sensor_data ORDER BY timestamp DESC LIMIT 25"

Write-Host "Starting query..." -ForegroundColor Cyan

# THIS IS THE ONLY SYNTAX THAT SURVIVES PowerShell + venv + your bucket
$QueryId = aws athena start-query-execution `
    --query-string $Query `
    --query-execution-context Database=manufacturing_db `
    --result-configuration OutputLocation=s3://aws-athena-query-results-283772629002-eu-north-1/ `
    --work-group primary `
    --query QueryExecutionId --output text

if (!$QueryId) { Write-Host "Failed – probably still missing S3 write permission on that bucket" -ForegroundColor Red; exit }

Write-Host "Query ID: $QueryId – waiting..." -ForegroundColor Yellow
do {
    Start-Sleep -Seconds 3
    $State = aws athena get-query-execution --query-execution-id $QueryId --query QueryExecution.Status.State --output text
} until ($State -ne "RUNNING")

if ($State -eq "SUCCEEDED") {
    Write-Host "`nLATEST 25 READINGS:`n" -ForegroundColor Green
    aws athena get-query-results --query-execution-id $QueryId --query "ResultSet.Rows[].{Timestamp:Data[0].VarCharValue, Batch:Data[1].VarCharValue, Temp:Data[2].VarCharValue, Press:Data[3].VarCharValue, Uptime:Data[4].VarCharValue, Cycle_s:Data[5].VarCharValue, Good:Data[6].VarCharValue, Total:Data[7].VarCharValue, OEE:Data[8].VarCharValue}" --output table
} else {
    Write-Host "Query $State" -ForegroundColor Red
}