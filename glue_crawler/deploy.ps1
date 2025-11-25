# Deployment Script for Manufacturing Sensor Data Glue Crawler
# This script provides a unified interface for deploying the Glue Crawler infrastructure

param(
    [string]$DeploymentMethod = "powershell",
    [string]$Region = "us-east-1",
    [switch]$StartCrawler,
    [switch]$Help
)

if ($Help) {
    Write-Host @"
Manufacturing Sensor Data Glue Crawler Deployment Script

Usage:
    .\deploy.ps1 [-DeploymentMethod <method>] [-Region <region>] [-StartCrawler] [-Help]

Parameters:
    -DeploymentMethod  Deployment method to use (powershell, cloudformation, python)
                       Default: powershell
    -Region           AWS region to deploy to
                       Default: us-east-1
    -StartCrawler     Start the crawler immediately after creation
    -Help             Show this help message

Examples:
    .\deploy.ps1 -DeploymentMethod powershell
    .\deploy.ps1 -DeploymentMethod cloudformation -Region us-west-2
    .\deploy.ps1 -DeploymentMethod python -StartCrawler
"@
    exit 0
}

# Configuration
$CrawlerName = "manufacturing-sensor-data-crawler"
$DatabaseName = "manufacturing_db"
$S3Bucket = "my-manufacturing-demo-bucket-2025"
$StackName = "manufacturing-sensor-crawler"

Write-Host "=== Manufacturing Sensor Data Glue Crawler Deployment ===" -ForegroundColor Green
Write-Host "Deployment Method: $DeploymentMethod" -ForegroundColor Yellow
Write-Host "Region: $Region" -ForegroundColor Yellow
Write-Host "Crawler: $CrawlerName" -ForegroundColor Yellow
Write-Host "Database: $DatabaseName" -ForegroundColor Yellow
Write-Host "S3 Bucket: $S3Bucket" -ForegroundColor Yellow
Write-Host ""

function Test-AWSCLI {
    try {
        $null = aws --version
        return $true
    }
    catch {
        Write-Host "❌ AWS CLI is not installed or not in PATH" -ForegroundColor Red
        Write-Host "Please install AWS CLI from: https://aws.amazon.com/cli/" -ForegroundColor Yellow
        return $false
    }
}

function Test-AWSCredentials {
    try {
        $result = aws sts get-caller-identity --region $Region 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "✅ AWS credentials are valid" -ForegroundColor Green
            return $true
        } else {
            Write-Host "❌ AWS credentials are invalid or not configured" -ForegroundColor Red
            Write-Host "Configure using: aws configure" -ForegroundColor Yellow
            return $false
        }
    }
    catch {
        Write-Host "❌ Error checking AWS credentials: $_" -ForegroundColor Red
        return $false
    }
}

function Deploy-PowerShell {
    Write-Host "Deploying using PowerShell script..." -ForegroundColor Cyan
    
    # Set region for this deployment
    $env:AWS_DEFAULT_REGION = $Region
    
    try {
        .\create_glue_crawler.ps1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "✅ PowerShell deployment completed successfully" -ForegroundColor Green
            return $true
        } else {
            Write-Host "❌ PowerShell deployment failed" -ForegroundColor Red
            return $false
        }
    }
    catch {
        Write-Host "❌ Error during PowerShell deployment: $_" -ForegroundColor Red
        return $false
    }
}

function Deploy-CloudFormation {
    Write-Host "Deploying using CloudFormation..." -ForegroundColor Cyan
    
    try {
        # Check if stack already exists
        $stackExists = aws cloudformation describe-stacks --stack-name $StackName --region $Region 2>&1
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Updating existing CloudFormation stack..." -ForegroundColor Yellow
            $command = "aws cloudformation update-stack --stack-name $StackName --template-body file://cloudformation_template.yaml --parameters ParameterKey=S3BucketName,ParameterValue=$S3Bucket --capabilities CAPABILITY_NAMED_IAM --region $Region"
        } else {
            Write-Host "Creating new CloudFormation stack..." -ForegroundColor Yellow
            $command = "aws cloudformation create-stack --stack-name $StackName --template-body file://cloudformation_template.yaml --parameters ParameterKey=S3BucketName,ParameterValue=$S3Bucket --capabilities CAPABILITY_NAMED_IAM --region $Region"
        }
        
        Invoke-Expression $command
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "✅ CloudFormation deployment initiated successfully" -ForegroundColor Green
            Write-Host "Monitor stack creation in AWS Console or using:" -ForegroundColor Yellow
            Write-Host "aws cloudformation describe-stacks --stack-name $StackName --region $Region" -ForegroundColor White
            return $true
        } else {
            Write-Host "❌ CloudFormation deployment failed" -ForegroundColor Red
            return $false
        }
    }
    catch {
        Write-Host "❌ Error during CloudFormation deployment: $_" -ForegroundColor Red
        return $false
    }
}

function Deploy-Python {
    Write-Host "Deploying using Python script..." -ForegroundColor Cyan
    
    # Check if Python is available
    try {
        $null = python --version
    }
    catch {
        Write-Host "❌ Python is not installed or not in PATH" -ForegroundColor Red
        Write-Host "Please install Python from: https://www.python.org/downloads/" -ForegroundColor Yellow
        return $false
    }
    
    # Install dependencies
    Write-Host "Installing Python dependencies..." -ForegroundColor Yellow
    pip install -r requirements.txt
    
    # Run Python script
    $startArg = if ($StartCrawler) { "--start" } else { "" }
    
    try {
        python create_glue_crawler.py --region $Region $startArg
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "✅ Python deployment completed successfully" -ForegroundColor Green
            return $true
        } else {
            Write-Host "❌ Python deployment failed" -ForegroundColor Red
            return $false
        }
    }
    catch {
        Write-Host "❌ Error during Python deployment: $_" -ForegroundColor Red
        return $false
    }
}

# Main deployment logic
Write-Host "Starting deployment checks..." -ForegroundColor Cyan

# Validate prerequisites
if (-not (Test-AWSCLI)) { exit 1 }
if (-not (Test-AWSCredentials)) { exit 1 }

Write-Host "Prerequisites validated successfully!" -ForegroundColor Green
Write-Host ""

# Execute deployment based on method
$success = $false

switch ($DeploymentMethod.ToLower()) {
    "powershell" {
        $success = Deploy-PowerShell
    }
    "cloudformation" {
        $success = Deploy-CloudFormation
    }
    "python" {
        $success = Deploy-Python
    }
    default {
        Write-Host "❌ Invalid deployment method: $DeploymentMethod" -ForegroundColor Red
        Write-Host "Valid methods: powershell, cloudformation, python" -ForegroundColor Yellow
        exit 1
    }
}

if ($success) {
    Write-Host ""
    Write-Host "🎉 Deployment completed successfully!" -ForegroundColor Green
    Write-Host ""
    Write-Host "Next steps:" -ForegroundColor Yellow
    Write-Host "1. Verify crawler in AWS Glue Console" -ForegroundColor White
    Write-Host "2. Start crawler if not already running" -ForegroundColor White
    Write-Host "3. Check created tables in Glue Data Catalog" -ForegroundColor White
    Write-Host ""
    Write-Host "Manual crawler start command:" -ForegroundColor Cyan
    Write-Host "aws glue start-crawler --name $CrawlerName --region $Region" -ForegroundColor White
} else {
    Write-Host ""
    Write-Host "❌ Deployment failed. Check the error messages above." -ForegroundColor Red
    exit 1
}