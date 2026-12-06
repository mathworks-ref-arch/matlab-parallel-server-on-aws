#!/usr/bin/env bash

# Copyright 2024-2026 The MathWorks, Inc.

PS4='+ [\d \t] '
set -x

# Source the S3 and EFS helper functions
MATHWORKS_REUSABLE_HELPERS_DIR="${MATHWORKS_REUSABLE_HELPERS_DIR:=/opt/mathworks/startup/reusable-helper-scripts}"
source "${MATHWORKS_REUSABLE_HELPERS_DIR}/s3_helpers.sh"
source "${MATHWORKS_REUSABLE_HELPERS_DIR}/efs_helpers.sh"

# This script configures the shared storage
# These paths will be owned by CLOUD_USER
TMP_MOUNT_PATH="/shared/tmp"

# Original S3 bucket variable with the 's3://' prefix
S3_BUCKET=${S3_BUCKET}
# Remove the 's3://' prefix to get just the bucket name
BUCKET_NAME="${S3_BUCKET#s3://}"

# Setup shared storage on the headnode
if [[ ${NODE_TYPE} == 'HEADNODE' ]]; then
    echo "Setting up shared storage on headnode"

    # Setup EFS if selected
    if [[ ${ENABLE_SHARED_FS} == 'EFS' ]] && [[ -n "${EFS_FILE_SYSTEM_ID}" ]]; then
        mount_efs "$PERSISTED_MOUNT_PATH" "$EFS_FILE_SYSTEM_ID" "$EFS_MOUNT_TARGET_IP" || exit 1
    fi

    # Setup EBS-based persisted storage
    if [[ ${ENABLE_SHARED_FS} == 'EBS' ]]; then
        /opt/mathworks/nfs-share/setup_NFS_with_TLS.sh -f "$PERSISTED_MOUNT_PATH" -p 20443
    fi

    # Wait for S3 bucket and mark temporary storage as available
    wait_for_s3_bucket "$S3_BUCKET"

    # Setup EBS for tmp storage if it exists and mark its existence in S3
    if [[ -d "$TMP_MOUNT_PATH" ]]; then
        /opt/mathworks/nfs-share/setup_NFS_with_TLS.sh -f "$TMP_MOUNT_PATH" -p 20443
        
        touch /tmp/TMP_EBS_EXIST
        upload_file_to_s3 "/tmp/TMP_EBS_EXIST" "${S3_BUCKET}"
    else
        touch /tmp/TMP_EBS_NOT_EXIST
        upload_file_to_s3 "/tmp/TMP_EBS_NOT_EXIST" "${S3_BUCKET}"
    fi

    # Clean up temporary files
    rm -f /tmp/TMP_EBS_*

else
    # Setup shared storage on worker nodes
    echo "Setting up shared storage on worker node"

    # Mount persisted EFS if selected
    if [[ ${ENABLE_SHARED_FS} == 'EFS' ]] && [[ -n "${EFS_FILE_SYSTEM_ID}" ]]; then
        mount_efs "$PERSISTED_MOUNT_PATH" "$EFS_FILE_SYSTEM_ID" "$EFS_MOUNT_TARGET_IP" || exit 1
    fi

    # Mount persisted shared EBS from headnode
    if [[ ${ENABLE_SHARED_FS} == 'EBS' ]]; then
        /opt/mathworks/nfs-share/setup_NFS_with_TLS.sh -f "$PERSISTED_MOUNT_PATH" -p 20443
    fi

    # Check TMP storage status and attempt to mount it if it exists on headnode
    wait_for_s3_bucket "$S3_BUCKET"
    # result=$(find_multiple_objects_in_S3_bucket "${BUCKET_NAME}" "pattern" "TMP_EBS_")
    result=$(exponential_backoff 2 30 5 find_multiple_objects_in_S3_bucket "${BUCKET_NAME}" "pattern" "TMP_EBS_")
    status=$?

    if [[ $status -eq 0 && $result == *"TMP_EBS_EXIST"* ]]; then
        /opt/mathworks/nfs-share/setup_NFS_with_TLS.sh -f "${TMP_MOUNT_PATH}" -p 20443
    elif [[ $status -eq 0 && $result == *"TMP_EBS_NOT_EXIST"* ]]; then
        echo "No TMP storage to set up"
    else
        echo "Unable to determine TMP storage status"
    fi

fi

echo "Shared storage setup completed"