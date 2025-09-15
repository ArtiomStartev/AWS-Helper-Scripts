#!/bin/bash

# Exit immediately if a command exits with a non-zero status
set -e

SRC_USER_POOL_ID="SRC_USER_POOL_ID" # (source) user pool ID
DST_USER_POOL_ID="DST_USER_POOL_ID" # (destination) user pool ID
# Default user password from Secrets Manager
DEFAULT_PASSWORD=$(aws secretsmanager get-secret-value --secret-id $DEFAULT_USER_PASSWORD_ARN --query SecretString --output text | jq -r .password)

# Function to delete ALL users from the destination user pool
delete_all_users_from_destination() {
  local response
  local user_names

  # List users in the destination user pool
  response=$(aws cognito-idp list-users --user-pool-id "$DST_USER_POOL_ID")
  if [[ $? -ne 0 ]]; then
    echo "Failed to list users from destination user pool"
    exit 1
  fi

  # Extract user names
  user_names=$(echo "$response" | jq -r '.Users[].Username')

  # Iterate through each user and delete them
  for username in $user_names; do
    aws cognito-idp admin-delete-user --user-pool-id "$DST_USER_POOL_ID" --username "$username"
    if [[ $? -ne 0 ]]; then
      echo "Failed to delete user $username from destination user pool"
    else
      echo "Deleted user $username from destination user pool"
    fi
  done
}

# Function to migrate users from source to destination user pool
migrate_users() {
  local response
  local users

  # Retrieve all users from the source user pool
  response=$(aws cognito-idp list-users --user-pool-id "$SRC_USER_POOL_ID")
  if [[ $? -ne 0 ]]; then
    echo "Failed to list users from source user pool"
    exit 1
  fi

  # Extract users
  users=$(echo "$response" | jq -c '.Users[]')

  # Iterate through each user
  for user in $users; do
    local user_email
    local formatted_email
    local attributes
    local username
    local user_status

    # Extract the email attribute
    user_email=$(echo "$user" | jq -r '.Attributes[] | select(.Name == "email") | .Value')

    # Format email
    formatted_email=$(format_email_for_migration "$user_email")
    if [[ $? -ne 0 ]]; then
      echo "Error formatting email for user $user_email"
      continue
    fi

    user_status=$(echo "$user" | jq -r '.UserStatus')

    # Filter out the 'sub' attribute => 'sub' is a unique, immutable identifier assigned by Cognito. Including it during user creation causes errors.
    attributes=$(echo "$user" | jq '[.Attributes[] | select(.Name != "sub")]')

    # Add email attribute that matches the formatted email
    attributes=$(echo "$attributes" | jq --arg email "$formatted_email" '. + [{"Name":"email","Value":$email}]')

    # Create user in the destination user pool
    aws cognito-idp admin-create-user \
      --user-pool-id "$DST_USER_POOL_ID" \
      --username "$formatted_email" \
      --user-attributes "$attributes" \
      --message-action "SUPPRESS"

    if [[ $? -ne 0 ]]; then
      echo "Failed to create user $user_email in destination user pool"
      continue
    fi

    case $user_status in
      "CONFIRMED")
        # Set the user's password to a known value
        aws cognito-idp admin-set-user-password \
          --user-pool-id "$DST_USER_POOL_ID" \
          --username "$formatted_email" \
          --password "$DEFAULT_PASSWORD" \
          --permanent

        if [[ $? -ne 0 ]]; then
          echo "Failed to set password for user $user_email"
          continue
        fi
        ;;

      "RESET_REQUIRED")
        # Set the user's password temporarily and mark as needing reset
        aws cognito-idp admin-set-user-password \
          --user-pool-id "$DST_USER_POOL_ID" \
          --username "$formatted_email" \
          --password "$DEFAULT_PASSWORD" \
          --permanent

        if [[ $? -ne 0 ]]; then
          echo "Failed to set password for user $user_email"
          continue
        fi

        aws cognito-idp admin-reset-user-password \
          --user-pool-id "$DST_USER_POOL_ID" \
          --username "$formatted_email"

        if [[ $? -ne 0 ]]; then
          echo "Failed to reset password for user $user_email"
          continue
        fi
        ;;

      "FORCE_CHANGE_PASSWORD")
        # Set the user's password temporarily to require change on next login
        aws cognito-idp admin-set-user-password \
          --user-pool-id "$DST_USER_POOL_ID" \
          --username "$formatted_email" \
          --password "$DEFAULT_PASSWORD" \
          --no-permanent

        if [[ $? -ne 0 ]]; then
          echo "Failed to set temporary password for user $user_email"
          continue
        fi
        ;;

      "UNCONFIRMED")
        echo "User $user_email is not confirmed, migrating without setting password."
        ;;

      "DISABLED")
        aws cognito-idp admin-disable-user \
          --user-pool-id "$DST_USER_POOL_ID" \
          --username "$formatted_email"

        if [[ $? -ne 0 ]]; then
          echo "Failed to disable user $user_email"
          continue
        fi
        ;;

        *)
          echo "Unexpected user status '$user_status' for user $user_email"
          ;;
    esac

    # Migrate user groups
    migrate_user_groups "$user_email" "$formatted_email"

    echo "Migrated user with email: $formatted_email"
  done

  echo "All users have been migrated."
}

# Function to migrate user groups
migrate_user_groups() {
  local src_username=$1
  local dst_username=$2

  group_names=$(aws cognito-idp admin-list-groups-for-user --user-pool-id "$SRC_USER_POOL_ID" --username "$src_username" | jq -r '.Groups[].GroupName')
  for group in $group_names; do
    aws cognito-idp admin-add-user-to-group --user-pool-id "$DST_USER_POOL_ID" --username "$dst_username" --group-name "$group"
    if [[ $? -ne 0 ]]; then
      echo "Failed to add user $dst_username to group $group"
    else
      echo "Added user $dst_username to group $group"
    fi
  done
}

# Function to format email for migration
format_email_for_migration() {
  local email=$1
  local formatted_email="PREFIX+${email//[@+]/.}@DOMAIN"
  echo "$formatted_email"
}

# 1. Delete ALL users from the destination user pool
delete_all_users_from_destination

# 2. Migrate users from source to destination user pool
migrate_users