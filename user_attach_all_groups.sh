#!/bin/bash

# Configuration
user_pool_id="USER_POOL_ID"  # Replace with your Cognito User Pool ID
username="EMAIL_OR_USERNAME"  # Replace with the username or email of the user to be added

# Get all group names
group_names=$(aws cognito-idp list-groups --user-pool-id "$user_pool_id" | jq -r '.Groups[].GroupName')

# Loop through all group names and add user to each group
for group_name in $group_names; do
    # Add user to group
    aws cognito-idp admin-add-user-to-group \
        --user-pool-id "$user_pool_id" \
        --username "$username" \
        --group-name "$group_name"

    # Check if command was successful
    if [ $? -eq 0 ]; then
        echo "User '$username' added to group '$group_name'"
    else
        echo "Error adding user '$username' to group '$group_name'" >&2
        # You can choose to exit here if an error is critical
        # exit 1
    fi
done