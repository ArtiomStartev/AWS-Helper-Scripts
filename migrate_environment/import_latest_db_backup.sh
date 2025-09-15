#!/bin/bash

# Exit immediately if a command exits with a non-zero status
set -e

# Get the database credentials from AWS Secrets Manager
DB_CREDENTIALS=$(aws secretsmanager get-secret-value --secret-id $DB_SECRET_ARN --query 'SecretString' --output text)
DB_HOST=$(echo $DB_CREDENTIALS | jq -r .host)
DB_USER=$(echo $DB_CREDENTIALS | jq -r .username)
DB_PASSWORD=$(echo $DB_CREDENTIALS | jq -r .password)

# Get the latest backup file from the S3 bucket (it takes the 4th column (file name) from the last line)
LATEST_BACKUP_FILE=$(aws s3 ls s3://$S3_BUCKET_NAME/backups/ --recursive | sort | tail -n 1 | awk '{print $4}')
if [ -z "$LATEST_BACKUP_FILE" ]; then
    echo "No backup file found in S3 bucket."
    exit 1
fi

echo "Latest backup file: $LATEST_BACKUP_FILE"

# Download the latest backup file
aws s3 cp s3://$S3_BUCKET_NAME/$LATEST_BACKUP_FILE /tmp/latest_backup.sql

# Import the latest backup into the destination database
mysql -h $DB_HOST -u $DB_USER -p$DB_PASSWORD $DB_NAME < /tmp/latest_backup.sql

echo "Database import completed successfully."