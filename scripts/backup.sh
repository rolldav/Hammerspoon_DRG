#!/bin/bash
# Compatible: Bash 3.2+ (macOS default)
# Description: Backup Hammerspoon configuration from ~/.hammerspoon

set -euo pipefail

# ===================================
# Configuration
# ===================================
HAMMERSPOON_DIR="$HOME/.hammerspoon"
BACKUP_DIR="$HOME/.hammerspoon_backups"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_NAME="hammerspoon_$TIMESTAMP"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ===================================
# Helper Functions
# ===================================
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# ===================================
# Backup Functions
# ===================================
create_backup() {
    if [ ! -d "$HAMMERSPOON_DIR" ]; then
        log_error "Hammerspoon directory not found: $HAMMERSPOON_DIR"
        exit 1
    fi

    log_info "Creating backup of Hammerspoon configuration..."

    # Create backup directory
    mkdir -p "$BACKUP_DIR"

    # Create backup
    BACKUP_PATH="$BACKUP_DIR/$BACKUP_NAME"
    cp -R "$HAMMERSPOON_DIR" "$BACKUP_PATH"

    # Calculate size
    SIZE="$(du -sh "$BACKUP_PATH" | cut -f1)"

    log_success "Backup created: $BACKUP_PATH ($SIZE)"

    # Create manifest
    log_info "Creating backup manifest..."
    cat > "$BACKUP_PATH/MANIFEST.txt" <<EOF
Hammerspoon Configuration Backup
================================
Created: $(date)
Source: $HAMMERSPOON_DIR
Backup: $BACKUP_PATH
Size: $SIZE

Files:
$(find "$BACKUP_PATH" -type f | sed "s|$BACKUP_PATH/||" | sort)
EOF

    log_success "Manifest created"
}

list_backups() {
    if [ ! -d "$BACKUP_DIR" ]; then
        log_info "No backups found"
        return
    fi

    log_info "Available backups:"
    echo ""

    cd "$BACKUP_DIR"
    for backup in hammerspoon_*; do
        if [ -d "$backup" ]; then
            SIZE="$(du -sh "$backup" | cut -f1)"
            DATE="$(echo "$backup" | sed 's/hammerspoon_//' | sed 's/_/ /' | sed 's/\([0-9]\{4\}\)\([0-9]\{2\}\)\([0-9]\{2\}\)/\1-\2-\3/')"
            echo -e "  ${GREEN}•${NC} $backup ($SIZE) - $DATE"
        fi
    done

    echo ""
}

cleanup_old_backups() {
    if [ ! -d "$BACKUP_DIR" ]; then
        return
    fi

    local KEEP="${1:-5}"
    log_info "Cleaning old backups (keeping last $KEEP)..."

    cd "$BACKUP_DIR"
    local COUNT="$(find . -maxdepth 1 -type d -name "hammerspoon_*" | wc -l | tr -d ' ')"

    if [ "$COUNT" -le "$KEEP" ]; then
        log_info "No cleanup needed ($COUNT backups, keeping $KEEP)"
        return
    fi

    ls -t hammerspoon_* | tail -n "+$((KEEP + 1))" | while read -r old_backup; do
        rm -rf "$old_backup"
        log_info "Removed: $old_backup"
    done

    log_success "Cleanup complete"
}

# ===================================
# Main
# ===================================
main() {
    echo ""
    log_info "========================================="
    log_info "Hammerspoon Configuration Backup"
    log_info "========================================="
    echo ""

    # Create backup
    create_backup

    # List all backups
    list_backups

    # Cleanup old backups
    cleanup_old_backups 5

    echo ""
    log_success "========================================="
    log_success "Backup Complete!"
    log_success "========================================="
    echo ""
    log_info "Backup location: $BACKUP_DIR/$BACKUP_NAME"
    echo ""
}

# ===================================
# Run Main
# ===================================
main
