#!/usr/bin/env bash
#
# Copyright 2024-2026 The MathWorks, Inc.

# mount_efs uses exponential_backoff, so source s3_helpers.sh before this file.

# Function to add a line to a file if it doesn't already exist
add_line_if_not_exists() {
    local line="$1"
    local file="$2"
    grep -qF -- "$line" "$file" || echo "$line" | sudo tee -a "$file"
}

# Function to mount EFS
mount_efs() {
    local mount_path="$1"
    local fs_id="$2"
    local mount_target_ip="$3"
    local mount_options="tls,_netdev"

    # The mount target is only in the headnode's subnet, so nodes in other AZs cannot resolve
    # the EFS DNS name. Connect to the mount target by its IP when it is given.
    if [[ -n "$mount_target_ip" ]]; then
        mount_options="${mount_options},mounttargetip=${mount_target_ip}"
    fi
    
    if ! mountpoint -q "$mount_path"; then
        echo "Mounting EFS $fs_id at $mount_path"
        mkdir -p "$mount_path"
        # Using EFS mount helper to mount the EFS with TLS encryption for data-in-transit.
        # EFS can also be mounted with IAM authentication, refer the below resources for more details.
        # https://docs.aws.amazon.com/efs/latest/ug/mounting-IAM-option.html
        # https://docs.aws.amazon.com/efs/latest/ug/iam-access-control-nfs-efs.html
        # Retry the mount, as the file system may not be reachable yet during boot.
        if exponential_backoff 2 30 5 \
            sudo mount \
                -t efs \
                -o "$mount_options" \
                "$fs_id":/ \
                "$mount_path"
        then
            sudo chown -R "${CLOUD_USER}:${CLOUD_USER}" "$mount_path"
            add_line_if_not_exists \
                "$fs_id:/ $mount_path efs $mount_options 0 0" \
                /etc/fstab
        else
            echo "Failed to mount EFS $fs_id at $mount_path"
            return 1
        fi
    else
        echo "EFS already mounted at $mount_path"
    fi
}
