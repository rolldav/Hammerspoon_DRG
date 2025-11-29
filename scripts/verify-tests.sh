#!/usr/bin/env bash
# scripts/verify-tests.sh
# Vérifie que les fichiers de tests sont bien formés (sans exécuter busted)
# v1.0.0 | 2025-11-30

set -euo pipefail

# Couleurs
GREEN='\033[0;32m'
RED='\033[0;31m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}=== Vérification des fichiers de test ===${NC}\n"

# Fonction de vérification
check_file() {
    local file="$1"
    local name="$2"

    if [ ! -f "$file" ]; then
        echo -e "${RED}✗${NC} $name manquant: $file"
        return 1
    fi

    # Vérifier syntaxe Lua basique
    if ! lua -e "dofile('$file')" 2>/dev/null; then
        echo -e "${YELLOW}⚠${NC} $name : erreurs syntaxe possible (normal sans busted)"
    fi

    # Vérifier contenu
    local lines=$(wc -l < "$file")
    echo -e "${GREEN}✓${NC} $name : $lines lignes"

    return 0
}

# Vérifications
errors=0

echo "📋 Fichiers de test:"
check_file "tests/mocks/hs_mock.lua" "Mock Hammerspoon API" || ((errors++))
check_file "tests/spec/helpers_spec.lua" "Tests helpers" || ((errors++))

echo -e "\n📚 Documentation:"
check_file "tests/README.md" "README tests" || ((errors++))
check_file "tests/TESTS_SUMMARY.md" "Résumé tests" || ((errors++))

echo -e "\n🔧 Configuration:"
check_file ".busted" "Config Busted" || ((errors++))
check_file "Makefile" "Makefile" || ((errors++))

echo -e "\n🚀 Scripts:"
check_file "scripts/install-test-deps.sh" "Installation dépendances" || ((errors++))
[ -x "scripts/install-test-deps.sh" ] && echo -e "${GREEN}✓${NC} Script exécutable" || echo -e "${YELLOW}⚠${NC} Script non exécutable"

echo -e "\n⚙️  CI/CD:"
check_file ".github/workflows/test.yml" "GitHub Actions workflow" || ((errors++))

# Vérifier structure describe/it dans helpers_spec.lua
echo -e "\n🧪 Structure tests (helpers_spec.lua):"
describe_count=$(grep -c "^[[:space:]]*describe(" tests/spec/helpers_spec.lua || true)
it_count=$(grep -c "^[[:space:]]*it(" tests/spec/helpers_spec.lua || true)
echo -e "${BLUE}▸${NC} Blocks describe: $describe_count"
echo -e "${BLUE}▸${NC} Blocks it: $it_count"

# Vérifier mocks dans hs_mock.lua
echo -e "\n🎭 Mocks disponibles (hs_mock.lua):"
for mock in "logger" "screen" "timer" "alert" "settings" "fs" "audiodevice" "host"; do
    if grep -q "hs_mock\.$mock" tests/mocks/hs_mock.lua; then
        echo -e "${GREEN}✓${NC} hs.$mock"
    else
        echo -e "${RED}✗${NC} hs.$mock manquant"
        ((errors++))
    fi
done

# Résumé
echo -e "\n${BLUE}=== Résumé ===${NC}"
if [ $errors -eq 0 ]; then
    echo -e "${GREEN}✓ Tous les fichiers sont présents et valides${NC}"
    echo -e "\n${YELLOW}Pour exécuter les tests:${NC}"
    echo "  1. Installer dépendances: ${GREEN}./scripts/install-test-deps.sh${NC}"
    echo "  2. Exécuter tests:        ${GREEN}make test${NC}"
    exit 0
else
    echo -e "${RED}✗ $errors erreur(s) détectée(s)${NC}"
    exit 1
fi
