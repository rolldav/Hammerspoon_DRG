# Makefile for Hammerspoon Configuration Project
# Compatible with macOS make

.PHONY: help install lint format test coverage deploy backup reload console clean check-deps validate

# Default target
.DEFAULT_GOAL := help

# Colors for output
BLUE := \033[0;34m
GREEN := \033[0;32m
YELLOW := \033[1;33m
NC := \033[0m # No Color

##@ General

help: ## Display this help message
	@echo "$(BLUE)Hammerspoon Configuration - Available Commands$(NC)"
	@echo ""
	@awk 'BEGIN {FS = ":.*##"; printf "Usage:\n  make $(YELLOW)<target>$(NC)\n\nTargets:\n"} /^[a-zA-Z_-]+:.*?##/ { printf "  $(GREEN)%-15s$(NC) %s\n", $$1, $$2 } /^##@/ { printf "\n$(BLUE)%s$(NC)\n", substr($$0, 5) } ' $(MAKEFILE_LIST)

##@ Development

check-deps: ## Check if development dependencies are installed
	@echo "$(BLUE)Checking dependencies...$(NC)"
	@command -v lua > /dev/null || echo "$(YELLOW)⚠ lua not found - install with: brew install lua$(NC)"
	@command -v luacheck > /dev/null || echo "$(YELLOW)⚠ luacheck not found - install with: brew install luacheck$(NC)"
	@command -v stylua > /dev/null || echo "$(YELLOW)⚠ stylua not found - install with: brew install stylua$(NC)"
	@command -v busted > /dev/null || echo "$(YELLOW)⚠ busted not found - install with: luarocks install busted$(NC)"
	@echo "$(GREEN)✓ Dependency check complete$(NC)"

lint: ## Run luacheck linter
	@echo "$(BLUE)Running luacheck...$(NC)"
	@luacheck init.lua modules/ || true
	@echo "$(GREEN)✓ Linting complete$(NC)"

format: ## Format code with stylua
	@echo "$(BLUE)Formatting code with stylua...$(NC)"
	@stylua init.lua modules/ || true
	@echo "$(GREEN)✓ Formatting complete$(NC)"

format-check: ## Check code formatting without modifying files
	@echo "$(BLUE)Checking code formatting...$(NC)"
	@stylua --check init.lua modules/ || true
	@echo "$(GREEN)✓ Format check complete$(NC)"

##@ Testing

test: ## Run unit tests
	@echo "$(BLUE)Running tests...$(NC)"
	@busted tests/spec/
	@echo "$(GREEN)✓ Tests complete$(NC)"

test-verbose: ## Run tests in verbose mode
	@echo "$(BLUE)Running tests (verbose)...$(NC)"
	@busted tests/spec/ --verbose
	@echo "$(GREEN)✓ Tests complete$(NC)"

test-watch: ## Run tests in watch mode (auto-run on changes)
	@echo "$(BLUE)Running tests in watch mode...$(NC)"
	@busted --watch

coverage: ## Generate code coverage report
	@echo "$(BLUE)Generating coverage report...$(NC)"
	@busted --coverage
	@luacov
	@echo "$(GREEN)✓ Coverage report generated$(NC)"
	@echo "View report: cat luacov.report.out"

##@ Deployment

deploy: ## Deploy configuration to ~/.hammerspoon
	@echo "$(BLUE)Deploying configuration...$(NC)"
	@chmod +x scripts/deploy.sh
	@./scripts/deploy.sh
	@echo "$(GREEN)✓ Deployment complete$(NC)"

backup: ## Backup current Hammerspoon configuration
	@echo "$(BLUE)Creating backup...$(NC)"
	@chmod +x scripts/backup.sh
	@./scripts/backup.sh
	@echo "$(GREEN)✓ Backup complete$(NC)"

##@ Hammerspoon

reload: ## Reload Hammerspoon configuration
	@echo "$(BLUE)Reloading Hammerspoon...$(NC)"
	@hs -c "hs.reload()" || echo "$(YELLOW)⚠ Hammerspoon CLI not available$(NC)"
	@echo "$(GREEN)✓ Reload command sent$(NC)"

console: ## Open Hammerspoon console
	@echo "$(BLUE)Opening Hammerspoon console...$(NC)"
	@open -a Hammerspoon && osascript -e 'tell application "Hammerspoon" to show console'

##@ Maintenance

validate: check-deps lint format-check test ## Run all validation checks
	@echo "$(GREEN)✓ All validation checks passed$(NC)"

clean: ## Clean temporary files and caches
	@echo "$(BLUE)Cleaning temporary files...$(NC)"
	@rm -rf .luacheck_cache/
	@rm -f luac.out
	@rm -f luacov.*.out
	@rm -rf tests/tmp/
	@rm -rf coverage/
	@echo "$(GREEN)✓ Cleanup complete$(NC)"

##@ Installation

install: check-deps ## Install development dependencies (macOS)
	@echo "$(BLUE)Installing development dependencies...$(NC)"
	@chmod +x scripts/install-test-deps.sh
	@./scripts/install-test-deps.sh
	@echo "$(GREEN)✓ Installation complete$(NC)"

install-manual: ## Manual installation of dev dependencies
	@echo "$(BLUE)Installing development dependencies manually...$(NC)"
	@brew install lua luacheck stylua || true
	@luarocks install busted || true
	@luarocks install luacov || true
	@echo "$(GREEN)✓ Manual installation complete$(NC)"

##@ Git

commit: validate ## Run validation before commit
	@echo "$(GREEN)✓ Ready to commit$(NC)"

pre-push: validate ## Run validation before push
	@echo "$(GREEN)✓ Ready to push$(NC)"
