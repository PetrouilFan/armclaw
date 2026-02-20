#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/logging.sh"

generate_checksum() {
    local file="$1"
    local output="${file}.sha256"
    
    sha256sum "$file" > "$output" || die "Failed to generate checksum for $file"
    log_info "Generated checksum: $output"
    cat "$output"
}

verify_checksum() {
    local file="$1"
    local checksum_file="${file}.sha256"
    
    if [ ! -f "$checksum_file" ]; then
        die "Checksum file not found: $checksum_file"
    fi
    
    sha256sum -c "$checksum_file" || die "Checksum verification failed for $file"
    log_info "Checksum verified: $file"
}
