# Tests Hammerspoon - Démarrage Rapide

## ⚡ Installation en 2 commandes

```bash
# 1. Installer les dépendances
./scripts/install-test-deps.sh

# 2. Lancer les tests
make test
```

---

## 📋 Commandes Essentielles

### Tests

```bash
make test              # Tests standard
make test-verbose      # Tests détaillés
make test-watch        # Auto-run on file change
make coverage          # Rapport de couverture
```

### Vérification

```bash
./scripts/verify-tests.sh    # Vérifier structure (sans Busted)
make lint                    # LuaCheck
make format                  # StyLua formatter
make validate                # Lint + Format + Tests
```

### Installation

```bash
make install           # Installation auto (recommandé)
make install-manual    # Installation manuelle
make check-deps        # Vérifier dépendances
```

---

## 🎯 Résultat Attendu

```
Running tests...
●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●●
59 successes / 0 failures / 0 errors / 0 pending : 0.012 seconds
✓ Tests complete
```

---

## 🐛 Problème ?

### Busted introuvable

```bash
# Vérifier installation
which busted

# Si vide, ajouter au PATH
export PATH="$(luarocks path --lr-bin):$PATH"

# Ou réinstaller
luarocks install busted
```

### Lua introuvable

```bash
brew install lua luarocks
```

---

## 📚 Documentation Complète

- **Installation** : `tests/README.md`
- **Résumé** : `tests/TESTS_SUMMARY.md`
- **Rapport** : `RAPPORT_TESTS.md`

---

**TL;DR** : `./scripts/install-test-deps.sh && make test`
