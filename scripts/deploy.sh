#!/bin/bash
# Compatible: Bash 3.2+ (macOS default)
# Description: Deploy Hammerspoon configuration to ~/.hammerspoon

set -euo pipefail

# ===================================
# Configuration
# ===================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HAMMERSPOON_DIR="$HOME/.hammerspoon"
BACKUP_DIR="$HOME/.hammerspoon_backups"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"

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
# Pre-deployment Checks
# ===================================
check_dependencies() {
    log_info "Checking dependencies..."

    # Check if Hammerspoon is installed
    if ! [ -d "/Applications/Hammerspoon.app" ]; then
        log_warning "Hammerspoon.app not found in /Applications/"
        log_info "Download from: https://github.com/Hammerspoon/hammerspoon/releases"
    fi

    # Check if luacheck is available
    if command -v luacheck > /dev/null 2>&1; then
        log_success "luacheck found: $(luacheck --version)"
    else
        log_warning "luacheck not found - install with: brew install luacheck"
    fi

    # Check if stylua is available
    if command -v stylua > /dev/null 2>&1; then
        log_success "stylua found: $(stylua --version)"
    else
        log_warning "stylua not found - install with: brew install stylua"
    fi
}

validate_lua_syntax() {
    log_info "Validating Lua syntax..."

    if [ ! -f "$PROJECT_ROOT/init.lua" ]; then
        log_error "init.lua not found in $PROJECT_ROOT"
        exit 1
    fi

    # Use Lua to check syntax if available
    if command -v lua > /dev/null 2>&1; then
        if lua -e "dofile('$PROJECT_ROOT/init.lua')" 2>&1 | grep -q "error"; then
            log_error "Lua syntax error detected in init.lua"
            exit 1
        fi
        log_success "Lua syntax validation passed"
    else
        log_warning "Lua not found - skipping syntax validation"
    fi
}

run_linter() {
    log_info "Running luacheck..."

    if command -v luacheck > /dev/null 2>&1; then
        cd "$PROJECT_ROOT"
        if luacheck init.lua modules/ 2>&1; then
            log_success "Linting passed"
        else
            log_warning "Linting found issues - review output above"
        fi
    else
        log_warning "Skipping linting - luacheck not installed"
    fi
}

# ===================================
# Backup Functions
# ===================================
create_backup() {
    if [ -d "$HAMMERSPOON_DIR" ]; then
        log_info "Creating backup of current Hammerspoon configuration..."

        mkdir -p "$BACKUP_DIR"

        BACKUP_PATH="$BACKUP_DIR/hammerspoon_$TIMESTAMP"
        cp -R "$HAMMERSPOON_DIR" "$BACKUP_PATH"

        log_success "Backup created: $BACKUP_PATH"

        # Clean old backups (keep last 5)
        log_info "Cleaning old backups (keeping last 5)..."
        cd "$BACKUP_DIR"
        ls -t | tail -n +6 | while read -r old_backup; do
            rm -rf "$old_backup"
            log_info "Removed old backup: $old_backup"
        done
    else
        log_info "No existing Hammerspoon configuration to backup"
    fi
}

# ===================================
# Deployment Functions
# ===================================
deploy_config() {
    log_info "Deploying Hammerspoon configuration..."

    # Create Hammerspoon directory if it doesn't exist
    mkdir -p "$HAMMERSPOON_DIR"

    # Copy init.lua
    log_info "Copying init.lua..."
    cp "$PROJECT_ROOT/init.lua" "$HAMMERSPOON_DIR/init.lua"

    # Copy modules directory if it exists
    if [ -d "$PROJECT_ROOT/modules" ]; then
        log_info "Copying modules..."
        mkdir -p "$HAMMERSPOON_DIR/modules"
        cp -R "$PROJECT_ROOT/modules/"* "$HAMMERSPOON_DIR/modules/" 2>/dev/null || true
    fi

    # Copy Spoons directory if it exists
    if [ -d "$PROJECT_ROOT/Spoons" ]; then
        log_info "Copying Spoons..."
        mkdir -p "$HAMMERSPOON_DIR/Spoons"
        cp -R "$PROJECT_ROOT/Spoons/"* "$HAMMERSPOON_DIR/Spoons/" 2>/dev/null || true
    fi

    log_success "Configuration deployed successfully"
}

reload_hammerspoon() {
    log_info "Reloading Hammerspoon..."

    if command -v hs > /dev/null 2>&1; then
        hs -c "hs.reload()" 2>/dev/null && \
            log_success "Hammerspoon reloaded" || \
            log_warning "Could not reload Hammerspoon - reload manually"
    else
        log_warning "Hammerspoon CLI not installed - reload manually"
        log_info "Install with: hs.ipc.cliInstall() in Hammerspoon console"
    fi
}

# ===================================
# Main Deployment Flow
# ===================================
main() {
    echo ""
    log_info "========================================="
    log_info "Hammerspoon Configuration Deployment"
    log_info "========================================="
    echo ""

    # Pre-deployment checks
    check_dependencies
    validate_lua_syntax
    run_linter

    # Backup current configuration
    create_backup

    # Deploy new configuration
    deploy_config

    # Reload Hammerspoon
    reload_hammerspoon

    echo ""
    log_success "========================================="
    log_success "Deployment Complete!"
    log_success "========================================="
    echo ""
    log_info "Next steps:"
    log_info "1. Open Hammerspoon: open -a Hammerspoon"
    log_info "2. Check console for errors: Cmd+Shift+C"
    log_info "3. Test hotkeys: Hyper+Z for diagnostics"
    echo ""
}

# ===================================
# Run Main
# ===================================
main
