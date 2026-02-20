#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/armclaw-env.sh"

ARMBIAN_BOARDS_DIR="${ARMBIAN_DIR}/config/boards"
OUTPUT_FILE="${MANIFESTS_DIR}/boards.json"

discover_boards() {
    local boards=()
    
    for board_file in "${ARMBIAN_BOARDS_DIR}"/*.conf "${ARMBIAN_BOARDS_DIR}"/*.csc "${ARMBIAN_BOARDS_DIR}"/*.wip "${ARMBIAN_BOARDS_DIR}"/*.eos "${ARMBIAN_BOARDS_DIR}"/*.tvb; do
        [ -f "$board_file" ] || continue
        
        local board_name
        board_name=$(basename "$board_file")
        local ext="${board_name##*.}"
        board_name="${board_name%.*}"
        
        local status
        case "$ext" in
            conf) status="supported" ;;
            csc) status="community" ;;
            wip) status="wip" ;;
            eos) status="eos" ;;
            tvb) status="tvbox" ;;
            *) continue ;;
        esac
        
        local board_family arch kernel_branch alarm_rootfs
        board_family=$(grep -E '^BOARDFAMILY=' "$board_file" 2>/dev/null | head -1 | cut -d'=' -f2 | tr -d '"' || echo "")
        arch=$(grep -E '^ARCH=' "$board_file" 2>/dev/null | head -1 | cut -d'=' -f2 | tr -d '"' || echo "arm64")
        kernel_branch=$(grep -E '^KERNEL_BRANCH=' "$board_file" 2>/dev/null | head -1 | cut -d'=' -f2 | tr -d '"' || echo "current")
        
        alarm_rootfs="aarch64"
        if [[ "$board_family" == "bcm2711" ]] || [[ "$board_family" == "bcm2712" ]] || [[ "$board_name" == rpi* ]]; then
            alarm_rootfs="rpi-aarch64"
        elif [[ "$arch" == "armhf" ]] || [[ "$arch" == "arm" ]]; then
            alarm_rootfs="armv7"
        fi
        
        local soc_family
        soc_family=$(grep -E '^BOARDFAMILY=' "$board_file" 2>/dev/null | head -1 | cut -d'=' -f2 | tr -d '"' || echo "unknown")
        
        local board_name_display
        board_name_display=$(grep -E '^BOARD_NAME=' "$board_file" 2>/dev/null | head -1 | cut -d'=' -f2 | tr -d '"' || echo "$board_name")
        
        local tier
        case "$status" in
            supported|community) tier="tier2" ;;
            wip|eos|tvbox) tier="tier3" ;;
            *) tier="tier2" ;;
        esac
        
        local entry
        entry=$(jq -n \
            --arg name "$board_name" \
            --arg display "$board_name_display" \
            --arg family "$soc_family" \
            --arg arch "$arch" \
            --arg branch "$kernel_branch" \
            --arg status "$status" \
            --arg tier "$tier" \
            --arg alarm "$alarm_rootfs" \
            '{
                board: $name,
                board_name: $display,
                board_family: $family,
                arch: $arch,
                kernel_branch: $branch,
                status: $status,
                tier: $tier,
                alarm_rootfs: $alarm
            }')
        
        boards+=("$entry")
    done
    
    local output
    output=$(printf '%s\n' "${boards[@]}" | jq -s '.')
    
    echo "$output" > "$OUTPUT_FILE"
    
    local count
    count=$(echo "$output" | jq 'length')
    log_info "Discovered $count boards"
    
    echo "$OUTPUT_FILE"
}

discover_boards
