# This script creates IAM role for AWS Glue using boto3.
# Ensure boto3 is installed: pip install boto3
# Usage: python create_glue_role.py

import boto3
import json
from dotenv import load_dotenv
import os

load_dotenv()

def create_glue_role():
    # Get AWS credentials from .env
    access_key = os.getenv('AWS_ACCESS_KEY_ID')
    secret_key = os.getenv('AWS_SECRET_ACCESS_KEY')
    region = os.getenv('AWS_DEFAULT_REGION')

    if not access_key or not secret_key or not region:
        print('AWS credentials or region missing in .env file.')
        return

    # Create IAM client
    iam = boto3.client(
        'iam',
        aws_access_key_id=access_key,
        aws_secret_access_key=secret_key,
        region_name=region
    )

    role_name = 'AWSGlueServiceRole-ManufacturingSensorData'

    # Define assume role policy
    assume_role_policy_document = {
        "Version": "2012-10-17",
        "Statement": [
            {
                "Effect": "Allow",
                "Principal": {
                    "Service": "glue.amazonaws.com"
                },
                "Action": "sts:AssumeRole"
            }
        ]
    }

    try:
        # Create the role
        print('Creating IAM role...')
        response = iam.create_role(
            RoleName=role_name,
            AssumeRolePolicyDocument=json.dumps(assume_role_policy_document),
            Description='Role for AWS Glue service to access resources'
        )
        print(f'Role {role_name} created successfully.')

        # Attach the AWSGlueServiceRole policy
        print('Attaching AWSGlueServiceRole policy...')
        iam.attach_role_policy(
            RoleName=role_name,
            PolicyArn='arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole'
        )
        print('Policy attached successfully.')

    except iam.exceptions.EntityAlreadyExistsException:
        print(f'Role {role_name} already exists.')
    except Exception as e:
        print(f'Error creating role: {e}')

if __name__ == '__main__':
    create_glue_role()