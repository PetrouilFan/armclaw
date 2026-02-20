#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/armclaw-env.sh"

BOARD="${1:-}"
TAG="${2:-}"
GITHUB_TOKEN="${3:-}"

if [ -z "$BOARD" ] || [ -z "$TAG" ]; then
    die "Usage: $0 <BOARD> <TAG> [GITHUB_TOKEN]"
fi

OUTPUT_BOARD_DIR="${OUTPUT_DIR}/${BOARD}"

if [ ! -d "$OUTPUT_BOARD_DIR" ]; then
    die "No output found for board: $BOARD"
fi

IMAGES=("$OUTPUT_BOARD_DIR"/*.img.xz)
if [ ${#IMAGES[@]} -eq 0 ] || [ ! -f "${IMAGES[0]}" ]; then
    die "No .img.xz files found in $OUTPUT_BOARD_DIR"
fi

IMAGE="${IMAGES[0]}"
CHECKSUM="${IMAGE}.sha256"

if [ ! -f "$CHECKSUM" ]; then
    die "No checksum file found for $IMAGE"
fi

GITHUB_API="https://api.github.com"

upload_asset() {
    local release_id="$1"
    local file="$2"
    local name="$3"
    
    local response
    response=$(curl -s -w "\n%{http_code}" -X POST \
        -H "Authorization: token ${GITHUB_TOKEN}" \
        -H "Accept: application/vnd.github+json" \
        -H "Content-Type: application/octet-stream" \
        --data-binary "@${file}" \
        "${GITHUB_API}/repos/${GITHUB_OWNER}/${GITHUB_REPO}/releases/${release_id}/assets?name=${name}")
    
    local http_code
    http_code=$(echo "$response" | tail -1)
    local body
    body=$(echo "$response" | sed '$d')
    
    if [ "$http_code" != "201" ]; then
        die "Failed to upload asset $name: HTTP $http_code - $body"
    fi
    
    log_info "Uploaded asset: $name"
}

get_or_create_release() {
    local tag="$1"
    
    local response
    response=$(curl -s -w "\n%{http_code}" -X GET \
        -H "Authorization: token ${GITHUB_TOKEN}" \
        -H "Accept: application/vnd.github+json" \
        "${GITHUB_API}/repos/${GITHUB_OWNER}/${GITHUB_REPO}/releases/tags/${tag}")
    
    local http_code
    http_code=$(echo "$response" | tail -1)
    local body
    body=$(echo "$response" | sed '$d')
    
    if [ "$http_code" = "200" ]; then
        local release_id
        release_id=$(echo "$body" | jq -r '.id')
        echo "$release_id"
        return 0
    fi
    
    if [ "$http_code" = "404" ]; then
        response=$(curl -s -w "\n%{http_code}" -X POST \
            -H "Authorization: token ${GITHUB_TOKEN}" \
            -H "Accept: application/vnd.github+json" \
            -H "Content-Type: application/json" \
            -d "{
                \"tag_name\": \"${tag}\",
                \"name\": \"Armclaw Release ${tag}\",
                \"draft\": false,
                \"prerelease\": false
            }" \
            "${GITHUB_API}/repos/${GITHUB_OWNER}/${GITHUB_REPO}/releases")
        
        http_code=$(echo "$response" | tail -1)
        body=$(echo "$response" | sed '$d')
        
        if [ "$http_code" != "201" ]; then
            die "Failed to create release: HTTP $http_code - $body"
        fi
        
        local release_id
        release_id=$(echo "$body" | jq -r '.id')
        echo "$release_id"
        return 0
    fi
    
    die "Failed to get/create release: HTTP $http_code - $body"
}

RELEASE_ID=$(get_or_create_release "$TAG")
log_info "Release ID: $RELEASE_ID"

upload_asset "$RELEASE_ID" "$IMAGE" "$(basename "$IMAGE")"
upload_asset "$RELEASE_ID" "$CHECKSUM" "$(basename "$CHECKSUM")"

upload_asset "$RELEASE_ID" "${MANIFESTS_DIR}/manifest.json" "manifest.json"
upload_asset "$RELEASE_ID" "${MANIFESTS_DIR}/failed_builds.json" "failed_builds.json"

log_info "Published release for $BOARD"
