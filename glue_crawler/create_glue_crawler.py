#!/usr/bin/env python3
"""
Python Script for Creating AWS Glue Crawler for Manufacturing Sensor Data
This script uses boto3 to programmatically create a Glue Crawler for sensor data cataloging
"""

import boto3
import json
import logging
from botocore.exceptions import ClientError, BotoCoreError, NoCredentialsError, PartialCredentialsError
from typing import Optional
from pathlib import Path
from dotenv import load_dotenv

# Load environment variables from a .env file located in the parent directory
dotenv_path = Path(__file__).resolve().parents[1] / ".env"
load_dotenv(dotenv_path)

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - [%(filename)s:%(lineno)d] %(message)s'
)
logger = logging.getLogger(__name__)

class GlueCrawlerManager:
    """Manages AWS Glue Crawler creation and configuration"""
    
    def __init__(self, region='us-east-1', profile: Optional[str] = None):
        """Initialize the Glue Crawler manager with AWS clients and optional profile

        If an AWS CLI profile name is provided it will be used to create a boto3 Session.
        Otherwise boto3 will use its default credential chain (env vars, shared credentials file, EC2/ECS metadata).
        """
        self.region = region
        if profile:
            session = boto3.Session(profile_name=profile, region_name=region)
        else:
            session = boto3.Session(region_name=region)

        self.glue_client = session.client('glue')
        self.iam_client = session.client('iam')
        self.sts_client = session.client('sts')
        
        # Configuration
        self.config = {
            'crawler_name': 'manufacturing-sensor-data-crawler',
            'database_name': 'manufacturing_db',
            'table_name': 'sensor_data',
            's3_path': 's3://my-manufacturing-demo-bucket-2025/sensor_data/',
            'iam_role': 'AWSGlueServiceRole-ManufacturingSensorData',
            'description': 'Glue Crawler for manufacturing sensor data with Hive-style partitioning'
        }
    
    def check_iam_role_exists(self):
        """Check if the required IAM role exists"""
        try:
            self.iam_client.get_role(RoleName=self.config['iam_role'])
            logger.info(f"IAM role {self.config['iam_role']} exists")
            return True
        except ClientError as e:
            if e.response['Error']['Code'] == 'NoSuchEntity':
                logger.error(f"IAM role {self.config['iam_role']} does not exist. Please create the IAM role with appropriate permissions first")
                return False
            else:
                logger.error(f"Error checking IAM role: {e}")
                return False

    def validate_credentials(self) -> bool:
        """Validate AWS credentials by calling STS GetCallerIdentity

        Returns True when credentials are available and valid. On failure it logs a helpful message
        describing how to configure credentials and returns False.
        """
        try:
            identity = self.sts_client.get_caller_identity()
            logger.info(f"Using AWS account: {identity.get('Account')}, user/role: {identity.get('Arn')}")
            return True
        except (NoCredentialsError, PartialCredentialsError):
            logger.error("AWS credentials not found. Configure credentials via one of the following:")
            logger.error("  - `export AWS_PROFILE=your-profile` (Linux/macOS) or set `AWS_PROFILE` env var on Windows")
            logger.error("  - `aws configure` to set a default profile in ~/.aws/credentials")
            logger.error("  - Set environment variables: AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY")
            return False
        except ClientError as e:
            logger.error(f"Failed to validate AWS credentials: {e}")
            return False
    
    def create_database(self):
        """Create the Glue database if it doesn't exist"""
        try:
            self.glue_client.create_database(
                DatabaseInput={
                    'Name': self.config['database_name'],
                    'Description': 'Database for manufacturing sensor data',
                    'Parameters': {
                        'comment': 'Manufacturing sensor data database'
                    }
                }
            )
            logger.info(f"Created database: {self.config['database_name']}")
        except ClientError as e:
            if e.response['Error']['Code'] == 'AlreadyExistsException':
                logger.info(f"Database {self.config['database_name']} already exists")
            else:
                logger.error(f"Error creating database: {e}")
                raise

    def create_iam_role(self) -> bool:
        """Create the IAM role required for the Glue crawler.

        The role will have the AWSGlueServiceRole policy attached, which
        provides the minimum permissions required for Glue to read from S3
        and write to the Glue Data Catalog. If the role already exists the
        method will simply return ``True``.
        """
        role_name = self.config['iam_role']
        try:
            # Check if role already exists – this is a guard in case the
            # check_iam_role_exists was called earlier.
            self.iam_client.get_role(RoleName=role_name)
            return True
        except ClientError as e:
            if e.response['Error']['Code'] != 'NoSuchEntity':
                logger.error(f"Unexpected error checking role existence: {e}")
                return False

        # Role does not exist – create it.
        assume_role_policy = {
            "Version": "2012-10-17",
            "Statement": [
                {
                    "Effect": "Allow",
                    "Principal": {"Service": "glue.amazonaws.com"},
                    "Action": "sts:AssumeRole"
                }
            ]
        }
        try:
            self.iam_client.create_role(
                RoleName=role_name,
                AssumeRolePolicyDocument=json.dumps(assume_role_policy),
                Description='Role for AWS Glue to access S3 and Data Catalog'
            )
            # Attach the AWSGlueServiceRole policy.
            self.iam_client.attach_role_policy(
                RoleName=role_name,
                PolicyArn='arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole'
            )
            return True
        except ClientError as e:
            logger.error(f"Failed to create IAM role {role_name}: {e}")
            return False
    
    def create_crawler(self):
        """Create the Glue crawler with all necessary configuration"""
        try:
            crawler_config = {
                'Name': self.config['crawler_name'],
                'Role': self.config['iam_role'],
                'DatabaseName': self.config['database_name'],
                'Description': self.config['description'],
                'Targets': {
                    'S3Targets': [
                        {
                            'Path': self.config['s3_path'],
                            'Exclusions': []
                        }
                    ]
                },
                'SchemaChangePolicy': {
                    'UpdateBehavior': 'UPDATE_IN_DATABASE',
                    'DeleteBehavior': 'LOG'
                },
                'RecrawlPolicy': {
                    'RecrawlBehavior': 'CRAWL_EVERYTHING'
                },
                'LineageConfiguration': {
                    'CrawlerLineageSettings': 'ENABLE'
                },
                'Configuration': json.dumps({
                    'Version': 1.0,
                    'CrawlerOutput': {
                        'Partitions': {
                            'AddOrUpdateBehavior': 'InheritFromTable'
                        }
                    },
                    'Grouping': {
                        'TableGroupingPolicy': 'CombineCompatibleSchemas'
                    }
                }),
                'Tags': {
                    'Project': 'ManufacturingSensorDemo',
                    'Environment': 'Demo',
                    'DataType': 'SensorData'
                }
            }
            
            self.glue_client.create_crawler(**crawler_config)
            logger.info(f"Successfully created crawler: {self.config['crawler_name']}")
            
        except ClientError as e:
            if e.response['Error']['Code'] == 'AlreadyExistsException':
                logger.info(f"Crawler {self.config['crawler_name']} already exists")
            else:
                logger.error(f"Error creating crawler: {e}")
                raise
    
    def start_crawler(self):
        """Start the Glue crawler"""
        try:
            self.glue_client.start_crawler(Name=self.config['crawler_name'])
            logger.info(f"Started crawler: {self.config['crawler_name']}")
        except ClientError as e:
            logger.error(f"Error starting crawler: {e}")
            raise
    
    def get_crawler_status(self):
        """Get the current status of the crawler"""
        try:
            response = self.glue_client.get_crawler(Name=self.config['crawler_name'])
            state = response['Crawler']['State']
            last_crawl = response['Crawler'].get('LastCrawl', {})
            
            logger.info(f"Crawler state: {state}")
            if last_crawl:
                logger.info(f"Last crawl status: {last_crawl.get('Status', 'N/A')}")
                logger.info(f"Last crawl message: {last_crawl.get('ErrorMessage', 'No errors')}")
            
            return state
        except ClientError as e:
            logger.error(f"Error getting crawler status: {e}")
            return None
    
    def run(self, start_immediately=False):
        """Main execution method to create and optionally start the crawler"""
        logger.info("Starting Glue Crawler setup process...")
        logger.info(f"Crawler Name: {self.config['crawler_name']}")
        logger.info(f"Database: {self.config['database_name']}")
        logger.info(f"S3 Path: {self.config['s3_path']}")
        
        try:
            # Ensure credentials are valid before proceeding
            if not self.validate_credentials():
                logger.error("Failed to complete setup: Unable to locate credentials")
                return False
            # Check if IAM role exists
            if not self.check_iam_role_exists():
                return False
            
            # Create database
            self.create_database()
            
            # Create crawler
            self.create_crawler()
            
            # Get initial status
            self.get_crawler_status()
            
            # Start crawler if requested
            if start_immediately:
                self.start_crawler()
                logger.info("Crawler started successfully")
            else:
                logger.info("Crawler created but not started")
                logger.info(f"To start manually: aws glue start-crawler --name {self.config['crawler_name']} --region {self.region}")
            
            return True
            
        except Exception as e:
            logger.error(f"Failed to complete setup: {e}", exc_info=True)
            return False

def main():
    """Main function with command line argument handling"""
    import argparse
    
    parser = argparse.ArgumentParser(description='Create AWS Glue Crawler for Manufacturing Sensor Data')
    parser.add_argument('--start', action='store_true', 
                       help='Start the crawler immediately after creation')
    parser.add_argument('--region', default='us-east-1',
                       help='AWS region (default: us-east-1)')
    parser.add_argument('--profile', default=None,
                       help='AWS CLI profile name to use for credentials')
    
    args = parser.parse_args()
    
    # Create and run the crawler manager
    manager = GlueCrawlerManager(region=args.region, profile=args.profile)
    success = manager.run(start_immediately=args.start)
    
    if success:
        print("\n✅ Setup completed successfully!")
    else:
        print("\n❌ Setup failed!")
        exit(1)

if __name__ == '__main__':
    main()
