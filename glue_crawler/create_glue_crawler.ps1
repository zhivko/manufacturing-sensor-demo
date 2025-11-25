# PowerShell Script for Creating Glue Crawler for Manufacturing Sensor Data
# This script creates an AWS Glue Crawler to catalog sensor data in S3

# Configuration variables
$CRAWLER_NAME = "manufacturing-sensor-data-crawler"
$DATABASE_NAME = "manufacturing_db"
$TABLE_NAME = "sensor_data"
$S3_PATH = "s3://my-manufacturing-demo-bucket-2025/sensor_data/"
$IAM_ROLE = "AWSGlueServiceRole-ManufacturingSensorData"
$REGION = "us-east-1"
$DESCRIPTION = "Glue Crawler for manufacturing sensor data with Hive-style partitioning"

Write-Host "Starting Glue Crawler creation process..." -ForegroundColor Green
Write-Host "Crawler Name: $CRAWLER_NAME" -ForegroundColor Yellow
Write-Host "Database: $DATABASE_NAME" -ForegroundColor Yellow
Write-Host "S3 Path: $S3_PATH" -ForegroundColor Yellow

try {
    # Step 1: Create the Glue Database if it doesn't exist
    Write-Host "Checking/Creating Glue Database..." -ForegroundColor Cyan
    try {
        aws glue create-database `
            --database-input "Name=$DATABASE_NAME,Description=Database for manufacturing sensor data" `
            --region $REGION
        Write-Host "Database created successfully" -ForegroundColor Green
    }
    catch {
        Write-Host "Database may already exist, continuing..." -ForegroundColor Yellow
    }

    # Step 2: Create the Glue Crawler
    Write-Host "Creating Glue Crawler..." -ForegroundColor Cyan
    
    # Prepare the JSON configuration
    $CrawlerConfig = @{
        Name = $CRAWLER_NAME
        Role = $IAM_ROLE
        DatabaseName = $DATABASE_NAME
        Description = $DESCRIPTION
        Targets = @{
            S3Targets = @(
                @{
                    Path = $S3_PATH
                    Exclusions = @()
                }
            )
        }
        SchemaChangePolicy = @{
            UpdateBehavior = "UPDATE_IN_DATABASE"
            DeleteBehavior = "LOG"
        }
        RecrawlPolicy = @{
            RecrawlBehavior = "CRAWL_EVERYTHING"
        }
        LineageConfiguration = @{
            CrawlerLineageSettings = "ENABLE"
        }
        Configuration = @{
            Version = 1.0
            CrawlerOutput = @{
                Partitions = @{
                    AddOrUpdateBehavior = "InheritFromTable"
                }
            }
            Grouping = @{
                TableGroupingPolicy = "CombineCompatibleSchemas"
            }
        }
    }

    # Convert to JSON and create crawler
    $CrawlerJson = $CrawlerConfig | ConvertTo-Json -Depth 10 -Compress
    aws glue create-crawler --cli-input-json $CrawlerJson --region $REGION

    Write-Host "Glue Crawler created successfully: $CRAWLER_NAME" -ForegroundColor Green

    # Step 3: Start the crawler (optional - uncomment if you want to run immediately)
    # Write-Host "Starting the crawler..." -ForegroundColor Cyan
    # aws glue start-crawler --name $CRAWLER_NAME --region $REGION

    Write-Host "Setup complete!" -ForegroundColor Green
    Write-Host "To run the crawler manually, use:" -ForegroundColor Yellow
    Write-Host "aws glue start-crawler --name $CRAWLER_NAME --region $REGION" -ForegroundColor White
}
catch {
    Write-Host "Error occurred: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Stack trace: $($_.ScriptStackTrace)" -ForegroundColor Red
    exit 1
}