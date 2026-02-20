#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/armclaw-env.sh"

INPUT_FILE="${MANIFESTS_DIR}/boards.json"
OVERRIDES_FILE="${ARMCLAW_ROOT}/config/tiers/tier-overrides.json"

classify_boards() {
    if [ ! -f "$INPUT_FILE" ]; then
        die "boards.json not found. Run discover-boards.sh first."
    fi
    
    local overrides="{ }"
    if [ -f "$OVERRIDES_FILE" ]; then
        overrides=$(cat "$OVERRIDES_FILE")
    fi
    
    local tmp_file
    tmp_file=$(mktemp)
    
    jq --argjson overrides "$overrides" '
        map(
            .tier = (
                if $overrides.overrides[.board] != null then
                    $overrides.overrides[.board]
                else
                    .tier
                end
            )
        )
    ' "$INPUT_FILE" > "$tmp_file" || die "Failed to classify boards"
    
    mv "$tmp_file" "$INPUT_FILE"
    
    local tier1 tier2 tier3
    tier1=$(jq '[.[] | select(.tier == "tier1")] | length' "$INPUT_FILE")
    tier2=$(jq '[.[] | select(.tier == "tier2")] | length' "$INPUT_FILE")
    tier3=$(jq '[.[] | select(.tier == "tier3")] | length' "$INPUT_FILE")
    
    log_info "Board classification: tier1=$tier1, tier2=$tier2, tier3=$tier3"
    
    local matrix_file="${ARMCLAW_ROOT}/.gitea/board-matrix.json"
    local matrix
    matrix=$(jq -r '.[].board' "$INPUT_FILE" | jq -R -s 'split("\n") | map(select(length > 0))' | jq '{board: .}')
    echo "$matrix" > "$matrix_file"
    log_info "Wrote board matrix to $matrix_file"
}

classify_boards
