# AWS Glue Crawler Implementation for Manufacturing Sensor Data

This directory contains comprehensive implementation scripts for creating an AWS Glue Crawler to catalog manufacturing sensor data stored in S3 with Hive-style partitioning.

## Overview

The implementation provides multiple deployment options:
- **PowerShell Script**: For Windows environments using AWS CLI
- **CloudFormation Template**: For infrastructure-as-code deployment
- **Python Script**: For programmatic creation using boto3
- **IAM Policy**: Required permissions for the Glue service role

## Configuration Details

### Target Infrastructure
- **S3 Path**: `s3://my-manufacturing-demo-bucket-2025/sensor_data/`
- **Database Name**: `manufacturing_db`
- **Table Name**: `sensor_data`
- **Crawler Name**: `manufacturing-sensor-data-crawler`
- **IAM Role**: `AWSGlueServiceRole-ManufacturingSensorData`
- **Region**: `us-east-1`

### Data Structure
- **Format**: CSV files
- **Partitioning**: Hive-style (year/month/day/machine)
- **Schema Inference**: Automatic with appropriate data types

## Implementation Files

### 1. PowerShell Script (`create_glue_crawler.ps1`)
**Purpose**: Create the Glue Crawler using AWS CLI commands in PowerShell

**Usage**:
```powershell
# Run the script
.\create_glue_crawler.ps1

# With AWS profile (if using multiple accounts)
$env:AWS_PROFILE = "your-profile"
.\create_glue_crawler.ps1
```

**Features**:
- Creates Glue database if it doesn't exist
- Configures crawler with proper schema change policies
- Supports Hive-style partitioning
- Includes error handling and logging

### 2. CloudFormation Template (`cloudformation_template.yaml`)
**Purpose**: Infrastructure-as-code deployment using AWS CloudFormation

**Usage**:
```bash
# Deploy using AWS CLI
aws cloudformation create-stack \
    --stack-name manufacturing-sensor-crawler \
    --template-body file://cloudformation_template.yaml \
    --parameters ParameterKey=S3BucketName,ParameterValue=my-manufacturing-demo-bucket-2025 \
    --capabilities CAPABILITY_NAMED_IAM

# Update existing stack
aws cloudformation update-stack \
    --stack-name manufacturing-sensor-crawler \
    --template-body file://cloudformation_template.yaml \
    --parameters ParameterKey=S3BucketName,ParameterValue=my-manufacturing-demo-bucket-2025 \
    --capabilities CAPABILITY_NAMED_IAM
```

**Resources Created**:
- IAM Role with necessary permissions
- Glue Database
- Glue Crawler with proper configuration
- CloudWatch Logs access

### 3. Python Script (`create_glue_crawler.py`)
**Purpose**: Programmatic creation using boto3 with advanced features

**Usage**:
```bash
# Install dependencies
pip install -r requirements.txt

# Create crawler without starting
python create_glue_crawler.py

# Create and start crawler immediately
python create_glue_crawler.py --start

# Use different region
python create_glue_crawler.py --region us-west-2
```

**Features**:
- Comprehensive error handling
- IAM role validation
- Crawler status monitoring
- Command-line argument support
- Detailed logging

### 4. IAM Policy (`iam_policy_glue_crawler.json`)
**Purpose**: Required permissions for the Glue service role

**Permissions Include**:
- S3 data access (read/write/list)
- Glue service operations
- CloudWatch Logs for monitoring
- EC2 network interface management
- KMS encryption/decryption

**Usage**:
```bash
# Attach policy to existing role
aws iam put-role-policy \
    --role-name AWSGlueServiceRole-ManufacturingSensorData \
    --policy-name ManufacturingSensorDataAccess \
    --policy-document file://iam_policy_glue_crawler.json
```

## Prerequisites

### AWS CLI Setup
```bash
# Configure AWS credentials
aws configure

# Or set environment variables
$env:AWS_ACCESS_KEY_ID = "your-access-key"
$env:AWS_SECRET_ACCESS_KEY = "your-secret-key"
$env:AWS_DEFAULT_REGION = "us-east-1"
```

### Required IAM Role
The IAM role `AWSGlueServiceRole-ManufacturingSensorData` must exist with:
- Trust relationship allowing Glue service to assume the role
- Permissions as defined in `iam_policy_glue_crawler.json`

### S3 Bucket Structure
The S3 bucket should have data organized with Hive-style partitioning:
```
s3://my-manufacturing-demo-bucket-2025/sensor_data/
├── year=2024/
│   ├── month=01/
│   │   ├── day=01/
│   │   │   ├── machine=M01/
│   │   │   │   └── data.csv
│   │   │   └── machine=M02/
│   │   │       └── data.csv
│   │   └── day=02/
│   │       └── ...
```

## Deployment Steps

### Option 1: PowerShell (Recommended for Windows)
1. Ensure AWS CLI is installed and configured
2. Run: `.\create_glue_crawler.ps1`
3. Start crawler manually if needed: `aws glue start-crawler --name manufacturing-sensor-data-crawler`

### Option 2: CloudFormation
1. Deploy stack using CLI or AWS Console
2. Monitor stack creation in CloudFormation
3. Verify resources in Glue console

### Option 3: Python
1. Install dependencies: `pip install -r requirements.txt`
2. Run script: `python create_glue_crawler.py --start`
3. Monitor progress in CloudWatch logs

## Monitoring and Troubleshooting

### Check Crawler Status
```bash
aws glue get-crawler --name manufacturing-sensor-data-crawler
```

### View Crawler Metrics
```bash
aws glue get-crawler-metrics
```

### Check Database and Tables
```bash
aws glue get-database --name manufacturing_db
aws glue get-tables --database-name manufacturing_db
```

### Common Issues
1. **IAM Role Missing**: Ensure the role exists with proper permissions
2. **S3 Access Denied**: Verify bucket permissions and IAM policy
3. **Partition Issues**: Check S3 path structure matches Hive-style partitioning
4. **Region Mismatch**: Ensure all resources are in the same region

## Security Considerations

- The IAM policy follows least privilege principle
- S3 bucket should have proper encryption enabled
- Consider using VPC endpoints for private network access
- Regularly review and update IAM policies

## Cost Optimization

- Use on-demand crawler execution (no scheduled runs)
- Configure appropriate data retention policies
- Monitor crawler run times and optimize as needed
- Consider using smaller worker types for development

## Support

For issues or questions:
1. Check AWS CloudWatch logs for detailed error messages
2. Verify IAM permissions and trust relationships
3. Ensure S3 bucket and data structure are correct
4. Review AWS Glue service limits and quotas