#!/usr/bin/env bash
# scripts/install-test-deps.sh
# Installation des dépendances de test pour Hammerspoon
# v1.0.0 | 2025-11-30

set -euo pipefail

# Couleurs
BLUE='\033[0;34m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Installation des dépendances de test Hammerspoon ===${NC}\n"

# Fonction pour vérifier si une commande existe
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Fonction pour afficher une étape
step() {
    echo -e "${BLUE}▸${NC} $1"
}

# Fonction pour succès
success() {
    echo -e "${GREEN}✓${NC} $1"
}

# Fonction pour avertissement
warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

# Fonction pour erreur
error() {
    echo -e "${RED}✗${NC} $1"
}

# 1. Vérifier Homebrew
if ! command_exists brew; then
    error "Homebrew n'est pas installé"
    echo -e "\n${YELLOW}Installez Homebrew depuis https://brew.sh/${NC}"
    exit 1
fi
success "Homebrew détecté"

# 2. Installer Lua
step "Installation de Lua..."
if command_exists lua; then
    warning "Lua déjà installé ($(lua -v 2>&1 | head -n1))"
else
    brew install lua
    success "Lua installé"
fi

# 3. Installer LuaRocks
step "Installation de LuaRocks..."
if command_exists luarocks; then
    warning "LuaRocks déjà installé ($(luarocks --version | head -n1))"
else
    brew install luarocks
    success "LuaRocks installé"
fi

# 4. Installer Busted
step "Installation de Busted (framework de test)..."
if command_exists busted; then
    warning "Busted déjà installé ($(busted --version 2>&1))"
else
    luarocks install busted
    success "Busted installé"
fi

# 5. Installer LuaCov (optionnel)
step "Installation de LuaCov (couverture de code)..."
if luarocks list | grep -q "^luacov$"; then
    warning "LuaCov déjà installé"
else
    luarocks install luacov || warning "LuaCov installation échec (optionnel)"
    success "LuaCov installé"
fi

# 6. Installer LuaCheck (linter, optionnel)
step "Installation de LuaCheck (linter)..."
if command_exists luacheck; then
    warning "LuaCheck déjà installé"
else
    brew install luacheck || warning "LuaCheck installation échec (optionnel)"
    success "LuaCheck installé"
fi

# 7. Installer StyLua (formatter, optionnel)
step "Installation de StyLua (formatter)..."
if command_exists stylua; then
    warning "StyLua déjà installé"
else
    brew install stylua || warning "StyLua installation échec (optionnel)"
    success "StyLua installé"
fi

# Résumé
echo -e "\n${GREEN}=== Installation terminée ===${NC}\n"

echo "Commandes disponibles:"
echo "  lua -v          : $(lua -v 2>&1 | head -n1)"
echo "  luarocks        : $(luarocks --version | head -n1)"
echo "  busted          : $(busted --version 2>&1 | head -n1)"

if command_exists luacheck; then
    echo "  luacheck        : $(luacheck --version 2>&1 | head -n1)"
fi

if command_exists stylua; then
    echo "  stylua          : $(stylua --version 2>&1 | head -n1)"
fi

echo -e "\n${BLUE}Prochaines étapes:${NC}"
echo "  1. Exécuter les tests : ${GREEN}make test${NC}"
echo "  2. Tests verbose      : ${GREEN}make test-verbose${NC}"
echo "  3. Couverture         : ${GREEN}make coverage${NC}"
echo "  4. Linter             : ${GREEN}make lint${NC}"
echo "  5. Formatter          : ${GREEN}make format${NC}"

echo -e "\n${YELLOW}Note:${NC} Si 'busted' n'est pas trouvé, relancez le terminal ou:"
echo "  export PATH=\"\$(luarocks path --lr-bin):\$PATH\""
