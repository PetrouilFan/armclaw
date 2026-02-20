#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/logging.sh"

MANIFESTS_DIR="${MANIFESTS_DIR:-/armclaw/manifests}"

write_manifest_entry() {
    local board="$1"
    local soc_family="$2"
    local arch="$3"
    local tier="$4"
    local alarm_rootfs="$5"
    local kernel_branch="$6"
    local armbian_board_file="$7"
    local image="$8"
    local sha256="$9"
    local gitea_release_url="${10:-}"
    local download_url="${11:-}"
    
    local entry
    entry=$(cat <<EOF
{
  "board": "$board",
  "soc_family": "$soc_family",
  "arch": "$arch",
  "tier": "$tier",
  "alarm_rootfs": "$alarm_rootfs",
  "kernel_branch": "$kernel_branch",
  "armbian_board_file": "$armbian_board_file",
  "built_at": "$(date -Iseconds)",
  "image": "$image",
  "sha256": "$sha256"${gitea_release_url:+, "gitea_release_url": "$gitea_release_url"}${download_url:+, "download_url": "$download_url"}
}
EOF
)
    
    local manifest_file="${MANIFESTS_DIR}/manifest.json"
    
    if [ ! -f "$manifest_file" ]; then
        echo "[]" > "$manifest_file"
    fi
    
    local tmp_file
    tmp_file=$(mktemp)
    
    jq --argjson entry "$entry" 'map(select(.board != "'"$board"'")) + [$entry]' "$manifest_file" > "$tmp_file" || {
        rm -f "$tmp_file"
        die "Failed to update manifest.json"
    }
    
    mv "$tmp_file" "$manifest_file"
    log_info "Written manifest entry for $board"
}

write_failed_build() {
    local board="$1"
    local tier="$2"
    local stage="$3"
    local error="$4"
    local log_url="${5:-}"
    
    local entry
    entry=$(cat <<EOF
{
  "board": "$board",
  "tier": "$tier",
  "failed_at": "$(date -Iseconds)",
  "stage": "$stage",
  "error": "$error"${log_url:+, "log_url": "$log_url"}
}
EOF
)
    
    local failed_file="${MANIFESTS_DIR}/failed_builds.json"
    
    if [ ! -f "$failed_file" ]; then
        echo "[]" > "$failed_file"
    fi
    
    local tmp_file
    tmp_file=$(mktemp)
    
    jq --argjson entry "$entry" '. + [$entry]' "$failed_file" > "$tmp_file" || {
        rm -f "$tmp_file"
        die "Failed to update failed_builds.json"
    }
    
    mv "$tmp_file" "$failed_file"
    log_info "Written failed build entry for $board at stage $stage"
}
