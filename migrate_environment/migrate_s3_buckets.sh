#!/bin/bash

# Exit immediately if a command exits with a non-zero status
set -e

# Array of source and destination bucket names
srcBuckets=("srcBuckets" "srcBuckets") # (source) S3 bucket names
dstBuckets=("dstBuckets" "dstBuckets") # (destination) S3 bucket names

# Check if the number of source and destination buckets match
if [ ${#srcBuckets[@]} -ne ${#dstBuckets[@]} ]; then
  echo "Source and Destination bucket count mismatch"
  exit 1
fi

# Iterate through each pair of source and destination buckets and perform the migration
for i in "${!srcBuckets[@]}"; do
  SRC_BUCKET=${srcBuckets[i]}
  DST_BUCKET=${dstBuckets[i]}

  echo "Migrating from $SRC_BUCKET to $DST_BUCKET"

  # Remove all objects from the destination bucket
  echo "Removing all objects from the destination bucket $DST_BUCKET..."
  aws s3 rm s3://$DST_BUCKET --recursive

  # Check if the delete operation was successful
  if [ $? -ne 0 ]; then
    echo "Failed to remove objects from $DST_BUCKET"
    exit 1
  fi

  # Copy all objects from the source bucket to the destination bucket
  echo "Copying all objects from the source bucket $SRC_BUCKET to the destination bucket $DST_BUCKET..."
  aws s3 cp s3://$SRC_BUCKET s3://$DST_BUCKET --recursive

  # Check if the copy operation was successful
  if [ $? -ne 0 ]; then
    echo "Failed to copy objects from $SRC_BUCKET to $DST_BUCKET"
    exit 1
  fi
done

echo "Migration completed successfully!"