#!/bin/bash

# Script to remove a specific attribute from a Cognito user by email

# Variables
USER_POOL_ID="USER_POOL_ID"  # Insert your User Pool ID here
USER_EMAIL="USER_EMAIL"  # Specify the user email
ATTRIBUTE_TO_REMOVE="ATTRIBUTE_TO_REMOVE"  # The user attribute to remove

# Remove the specified attribute for the user using their email
aws cognito-idp admin-delete-user-attributes --user-pool-id "$USER_POOL_ID" --username "$USER_EMAIL" --user-attribute-names "$ATTRIBUTE_TO_REMOVE"

# Check if the attribute removal was successful
if [ $? -eq 0 ]; then
  echo "Successfully removed attribute '$ATTRIBUTE_TO_REMOVE' for user with email: $USER_EMAIL"
else
  echo "Error: Failed to remove attribute '$ATTRIBUTE_TO_REMOVE' for user with email: $USER_EMAIL"
  exit 1
fi
