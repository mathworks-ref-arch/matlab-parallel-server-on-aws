#!/usr/bin/env bash
# Copyright 2026 The MathWorks, Inc.
# Sourced by installers to load and report the build configuration.

build_env_file=/var/tmp/config/matlab/.env
source "$build_env_file"

while IFS= read -r build_env_line || [[ -n "$build_env_line" ]]; do
  if [[ "$build_env_line" =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)= ]]; then
    build_env_key="${BASH_REMATCH[1]}"
    printf '%s=%s\n' "$build_env_key" "${!build_env_key}"
  fi
done < "$build_env_file"
