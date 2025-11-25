# Manufacturing Sensor Data Lake Demo (AWS)

End-to-end modern data lake pattern used in manufacturing:

- Python → generates realistic sensor data (temperature, pressure, OEE, etc.)
- Partitioned upload to S3 (year/month/day/machine)
- AWS Glue Crawler → catalog table
- Query with Athena (serverless Spark SQL)
- Ready for QuickSight / Snowflake / Databricks

**Tech stack**: Python • pandas • boto3 • AWS S3 • AWS Glue • Athena (Spark SQL) • partitioned data lake

For use in Manufacturing digitalisation.

### How to run

1. `pip install -r requirements.txt`
2. Create S3 bucket + update BUCKET_NAME in script
3. `python data_generator.py`
4. Create Glue Crawler pointing to `s3://my-manufacturing-demo-bucket-2025/sensor_data/`
5. Run queries in Athena (see queries/ folder)

### AWS Credentials

The scripts use `boto3` for AWS API access and require credentials to be configured. Configure credentials by one of the following methods before running the crawler or generator:

- Use an AWS CLI profile and pass `--profile` to the script, e.g. `python glue_crawler/create_glue_crawler.py --profile demo`
	- Create a named profile using `aws configure --profile demo`, then run:
		`python glue_crawler/create_glue_crawler.py --profile demo`
- Run `aws configure` to create a default profile in `~/.aws/credentials`
- Set environment variables: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, and optionally `AWS_SESSION_TOKEN` and `AWS_REGION`

Make sure the credentials used have the required permissions to create Glue crawlers, IAM roles, and S3 access.

Screenshots: Athena results, QuickSight dashboard (coming)


Setting up rolels in AWS:

Go attach IAMFullAccess to user1 in the console (takes 20 seconds), then repeat your command:
PowerShellaws iam create-role --role-name ManufacturingSensorRole --assume-role-policy-document file://trust-policy.json --description "Role for manufacturing sensor demo"
It will succeed 100%.
When you confirm it worked, I’ll give you the exact next commands to attach policies and use the role with Lambda/EC2/whatever you need for the manufacturing-sensor-demo.1.9sFast(.venv) PS C:\git\aws_proj\manufacturing-sensor-demo> aws iam create-role `
--role-name ManufacturingSensorRole --assume-role-policy-document file://trust-policy.json
--description "Role for manufacturing sensor demo (EC2/Lambda)"
File association not found for extension .py
{
    "Role": {
        "Path": "/",
        "RoleName": "ManufacturingSensorRole",
        "RoleId": "AROAUEERKWAFOQRLYLXKA",
        "Arn": "arn:aws:iam::283772629002:role/ManufacturingSensorRole",
        "CreateDate": "2025-11-25T18:43:22Z",
        "AssumeRolePolicyDocument": {
            "Version": "2012-10-17",
            "Statement": [
                {
                    "Effect": "Allow",
                    "Principal": {
                        "Service": "ec2.amazonaws.com"
                    },
                    "Action": "sts:AssumeRole"
                }
            ]
        }
    }
}

Perfect! The role ManufacturingSensorRole is now created successfully
arn:aws:iam::283772629002:role/ManufacturingSensorRole
Now let’s finish the usual next steps so the role is actually useful for your manufacturing-sensor-demo.
Quick next commands (copy-paste one by one)
PowerShell# 1. Give the role permissions to write logs to CloudWatch (almost always needed)
aws iam attach-role-policy --role-name ManufacturingSensorRole --policy-arn arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy

# 2. Give it S3 access (adjust bucket name or use FullAccess only for demo)
aws iam attach-role-policy --role-name ManufacturingSensorRole --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess

# 3. (Optional but common) Allow reading SSM parameters, secrets, etc.
aws iam attach-role-policy --role-name ManufacturingSensorRole --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore

# 4. (If you ever run this on Lambda instead of EC2, add Lambda basic execution)
aws iam attach-role-policy --role-name ManufacturingSensorRole --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole

## Create crawler

# 1. Create the Glue database
aws glue create-database --cli-input-json '{\"DatabaseInput\": {\"Name\": \"manufacturing_db\"}}'

# 2. Create the crawler (exact S3 path you gave)
```
aws glue create-crawler --name manufacturing-sensor-crawler --role arn:aws:iam::283772629002:role/ManufacturingSensorRole --database-name manufacturing_db --targets '{\"S3Targets\":[{\"Path\":\"s3://my-manufacturing-demo-bucket-2025/sensor_data/\"}]}' --schema-change-policy '{\"UpdateBehavior\":\"UPDATE_IN_DATABASE\",\"DeleteBehavior\":\"LOG\"}'
```

output crawler data
```
while ($true) { Clear-Host; aws glue get-crawler --name manufacturing-sensor-crawler --query "Crawler.{Name:Name, State:State, LastRun:LastCrawl.Status}" --output table; Start-Sleep 5 }
```


# 3. Start the crawler immediately
aws glue start-crawler --name manufacturing-sensor-crawler

## update policy
(.venv) PS C:\git\aws_proj\manufacturing-sensor-demo> aws iam update-assume-role-policy --role-name ManufacturingSensorRole --policy-document '{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"Service\":[\"ec2.amazonaws.com\",\"glue.amazonaws.com\"]},\"Action\":\"sts:AssumeRole\"}]}'

## test state of crawler
```
(.venv) PS C:\git\aws_proj\manufacturing-sensor-demo> aws glue get-crawler --name manufacturing-sensor-crawler --query "Crawler.{State:State, LastRun:LastCrawl.Status}"        
{
    "State": "READY",
    "LastRun": "SUCCEEDED"
}
```

https://283772629002-blbjybb3.eu-central-1.console.aws.amazon.com/glue/home?region=eu-central-1#/v2/data-catalog/crawlers
show
![AWS Glue Crawler succeeded](aws_manufacturing_sensor_crawler.png)


## test tables for crawler were created
```
(.venv) PS C:\git\aws_proj\manufacturing-sensor-demo> aws glue get-tables --database-name manufacturing_db --query "TableList[].Name" --output table
-----------------
|   GetTables   |
+---------------+
|  sensor_data  |
+---------------+
```

## Allow user1 to create alarms
```
aws iam put-user-policy --user-name user1 --policy-name AllowManufacturingSNS --policy-document '{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":[\"sns:CreateTopic\",\"sns:DeleteTopic\",\"sns:Subscribe\",\"sns:Unsubscribe\",\"sns:Publish\",\"sns:ListTopics\",\"sns:ListSubscriptionsByTopic\"],\"Resource\":\"arn:aws:sns:eu-north-1:283772629002:ManufacturingSensorAlerts*\"}]}'
```

## Creating Athena CloudWatch alarms

Give user1 this permission: CloudWatchFullAccess
In
https://283772629002-blbjybb3.us-east-1.console.aws.amazon.com/iam/home#/users/details/user1?section=permissions

use
```
aws_cript_to_create_alarms.ps1
```

output
```
aws configure set region eu-north-1
aws configure set output json

.\aws_cript_to_create_alarms.ps1

Creating CYCLE_TIME-ALARM ...
   Done
Creating OEE-ALARM ...
   Done
Creating PRESSURE-ALARM ...
   Done
Creating QUALITY-ALARM ...
   Done
Creating TEMPERATURE-ALARM ...
   Done
Creating UPTIME-ALARM ...
   Done

ALL 6 ALARMS ARE NOW LIVE! You will get emails within 5–10 minutes if any sensor goes out of spec.
```

## test aws query
```
aws_script_to_query.ps1
```

output:
```
(.venv) PS C:\git\aws_proj\manufacturing-sensor-demo> .\aws_script_to_query.ps1
Starting query...
Query ID: 52b64368-d218-44fb-ad07-b7304030540f – waiting...

LATEST 25 READINGS:

---------------------------------------------------------------------------------------------------------------------------------------------------------------
|                                                                       GetQueryResults                                                                       |
+-------------------------+------------------------+-------------+---------+-----------+--------------+----------------------+---------------+----------------+
|          Batch          |        Cycle_s         |    Good     |   OEE   |   Press   |    Temp      |      Timestamp       |     Total     |    Uptime      |
+-------------------------+------------------------+-------------+---------+-----------+--------------+----------------------+---------------+----------------+
|  batch_id               |  actual_cycle_time_sec |  good_parts |  oee    |  pressure |  temperature |  timestamp           |  total_parts  |  uptime_ratio  |
|  BATCH-M04-20251104-0049|  12.53                 |  99         |  0.8368 |  4.622    |  77.25       |  2025-11-04 17:19:00 |  100          |  0.9218        |
|  BATCH-M01-20251104-0049|  14.51                 |  97         |  0.7577 |  4.302    |  77.97       |  2025-11-04 17:19:00 |  100          |  0.8526        |
|  BATCH-M02-20251104-0049|  13.95                 |  98         |  0.783  |  5.665    |  81.2        |  2025-11-04 17:19:00 |  100          |  0.8902        |
|  BATCH-M03-20251104-0049|  14.6                  |  96         |  0.805  |  4.276    |  80.35       |  2025-11-04 17:19:00 |  100          |  0.8976        |
|  BATCH-M03-20251104-0049|  13.44                 |  99         |  0.7675 |  5.197    |  79.15       |  2025-11-04 17:18:00 |  100          |  0.9009        |
|  BATCH-M02-20251104-0049|  13.87                 |  100        |  0.785  |  4.212    |  75.86       |  2025-11-04 17:18:00 |  100          |  0.9011        |
|  BATCH-M04-20251104-0049|  13.72                 |  98         |  0.7326 |  5.533    |  76.99       |  2025-11-04 17:18:00 |  100          |  0.8615        |
|  BATCH-M01-20251104-0049|  12.85                 |  95         |  0.855  |  3.977    |  77.8        |  2025-11-04 17:18:00 |  100          |  0.9871        |
|  BATCH-M03-20251104-0049|  13.67                 |  97         |  0.8842 |  5.063    |  74.53       |  2025-11-04 17:17:00 |  100          |  0.9161        |
|  BATCH-M01-20251104-0049|  14.26                 |  95         |  0.7977 |  5.276    |  73.37       |  2025-11-04 17:17:00 |  100          |  0.8752        |
|  BATCH-M02-20251104-0049|  14.64                 |  96         |  0.786  |  5.168    |  73.99       |  2025-11-04 17:17:00 |  100          |  0.8887        |
|  BATCH-M04-20251104-0049|  12.87                 |  97         |  0.7998 |  4.11     |  77.77       |  2025-11-04 17:17:00 |  100          |  0.8918        |
|  BATCH-M04-20251104-0049|  13.01                 |  96         |  0.7957 |  4.505    |  72.89       |  2025-11-04 17:16:00 |  100          |  0.9023        |
|  BATCH-M03-20251104-0049|  14.31                 |  96         |  0.812  |  4.865    |  76.22       |  2025-11-04 17:16:00 |  100          |  0.8749        |
|  BATCH-M02-20251104-0049|  12.09                 |  97         |  0.9212 |  5.18     |  76.05       |  2025-11-04 17:16:00 |  100          |  0.9834        |
|  BATCH-M01-20251104-0049|  14.62                 |  95         |  0.8502 |  4.891    |  74.05       |  2025-11-04 17:16:00 |  100          |  0.9216        |
|  BATCH-M02-20251104-0049|  15.29                 |  97         |  0.7849 |  3.921    |  74.88       |  2025-11-04 17:15:00 |  100          |  0.8669        |
|  BATCH-M04-20251104-0049|  12.83                 |  98         |  0.9406 |  4.613    |  81.78       |  2025-11-04 17:15:00 |  100          |  0.9954        |
|  BATCH-M01-20251104-0049|  12.72                 |  95         |  0.8322 |  5.245    |  74.72       |  2025-11-04 17:15:00 |  100          |  0.9131        |
|  BATCH-M03-20251104-0049|  12.45                 |  99         |  0.9167 |  3.822    |  71.45       |  2025-11-04 17:15:00 |  100          |  0.9681        |
|  BATCH-M04-20251104-0049|  12.44                 |  99         |  0.8828 |  5.154    |  79.8        |  2025-11-04 17:14:00 |  100          |  0.922         |
|  BATCH-M02-20251104-0049|  13.32                 |  96         |  0.8534 |  4.718    |  80.15       |  2025-11-04 17:14:00 |  100          |  0.9721        |
|  BATCH-M03-20251104-0049|  13.94                 |  97         |  0.8661 |  3.867    |  75.52       |  2025-11-04 17:14:00 |  100          |  0.9283        |
|  BATCH-M01-20251104-0049|  14.03                 |  95         |  0.8232 |  4.123    |  78.91       |  2025-11-04 17:14:00 |  100          |  0.8618        |
|  BATCH-M03-20251104-0049|  15.64                 |  97         |  0.7133 |  4.891    |  71.15       |  2025-11-04 17:13:00 |  100          |  0.8535        |
+-------------------------+------------------------+-------------+---------+-----------+--------------+----------------------+---------------+----------------+
(.venv) PS C:\git\aws_proj\manufacturing-sensor-demo> 
```

## test sensor alarm

# Trigger multiple alarms at once
@"
timestamp,batch_id,temperature,pressure,uptime_ratio,actual_cycle_time_sec,good_parts,total_parts,oee
2025-11-25T$(Get-Date -Format HH:mm:ss)Z,ALERT-001,999.0,9.9,0.10,99.9,5,100,0.05
"@ | Out-File -Encoding utf8 trigger_all_alarms.csv

aws s3 cp trigger_all_alarms.csv s3://my-manufacturing-demo-bucket-2025/sensor_data/
aws glue start-crawler --name manufacturing-sensor-crawler


## Alarms
![AWS Glue Crawler succeeded](aws_alarms.png)

