#!/bin/bash

# Variables
USER_POOL_ID="USER_POOL_ID" # Insert your User Pool ID here
EXCEPT_EMAILS=("") # Replace with the emails you want to exclude

# Convert the array of emails to a JSON array
EXCEPT_EMAILS_JSON=$(printf '%s\n' "${EXCEPT_EMAILS[@]}" | jq -R . | jq -s .)

# Retrieve all users from the user pool
response=$(aws cognito-idp list-users --user-pool-id "$USER_POOL_ID")

# Extract users
users=$(echo "$response" | jq -c '.Users[]')

# Iterate through each user
for user in $users; do
  username=$(echo "$user" | jq -r '.Username')
  user_email=$(echo "$user" | jq -r '.Attributes[] | select(.Name == "email") | .Value')

  # Check if the user's email is in the list of emails to exclude
  if echo "$EXCEPT_EMAILS_JSON" | jq -e --arg user_email "$user_email" 'index($user_email)' > /dev/null; then
    echo "Skipping user: $username with email: $user_email"
  else
    # Delete the user
    aws cognito-idp admin-delete-user --user-pool-id "$USER_POOL_ID" --username "$username"
    echo "Deleted user: $username with email: $user_email"
  fi
done