# Tests Unitaires Hammerspoon

## Installation des dépendances

### 1. Installer Lua et LuaRocks

```bash
# Via Homebrew
brew install lua luarocks
```

### 2. Installer Busted (framework de test)

```bash
# Via LuaRocks
luarocks install busted

# Vérifier l'installation
busted --version
```

### 3. (Optionnel) Installer LuaCov pour la couverture

```bash
luarocks install luacov
```

## Structure des tests

```
tests/
├── README.md              # Ce fichier
├── mocks/
│   └── hs_mock.lua       # Mock de l'API Hammerspoon
└── spec/
    └── helpers_spec.lua  # Tests des fonctions helpers
```

## Exécution des tests

### Via Make (recommandé)

```bash
# Tests standard
make test

# Tests verbose
make test-verbose

# Tests avec couverture
make coverage

# Watch mode (auto-run on changes)
make test-watch
```

### Via Busted directement

```bash
# Tous les tests
busted tests/spec/

# Tests verbose
busted tests/spec/ --verbose

# Tests avec pattern
busted tests/spec/ --pattern="_spec%.lua$"

# Tests avec couverture
busted tests/spec/ --coverage
```

## Fonctions testées

### `_trim(s)`
- Supprime les espaces en début et fin de chaîne
- Gère nil, chaînes vides, tabs, newlines
- **Tests** : 9 cas

### `_isBuiltin(screen)`
- Détecte si un écran est intégré (Built-in, Retina, Liquid)
- **Tests** : 7 cas

### `_isVirtual(screen)`
- Détecte si un écran est virtuel (BetterDisplay, Sidecar, etc.)
- Insensible à la casse
- **Tests** : 11 cas

### `_validateToken(token, risk_level)`
- Valide les tokens selon le niveau de risque
- Niveaux : low, medium, high, critical
- **Tests** : 12 cas

### `_center(screen)`
- Calcule le centre d'un écran
- Gère coordonnées négatives, offsets
- **Tests** : 5 cas

### Toast debouncing
- Conversion de types pour messages
- Gestion durée par défaut
- **Tests** : 5 cas

## Coverage attendue

- **Objectif** : >80% sur fonctions helpers
- **Fonctions critiques** : 100% (`_validateToken`, `_isVirtual`)

## Tests à ajouter

1. **init_spec.lua** : Tests d'intégration
2. **docklock_spec.lua** : Tests logique DockLock
3. **dns_spec.lua** : Tests flush DNS
4. **mic_spec.lua** : Tests auto-mute micro
5. **url_spec.lua** : Tests URL actions

## Debugging

### Tests qui échouent

```bash
# Verbose avec stack traces
busted tests/spec/ --verbose --output=spec

# Pattern spécifique
busted tests/spec/ --filter="trim"
```

### Vérifier les mocks

```bash
lua -e "print(require('tests.mocks.hs_mock').logger)"
```

## CI/CD

Le fichier `.busted` contient 3 profils :
- **default** : Tests standard
- **coverage** : Avec rapport de couverture
- **ci** : Pour CI/CD (output JUnit XML)

```bash
# Mode CI
busted tests/spec/ --config-file=.busted --pattern="_spec%.lua$" --output=junit --output-file=test-results.xml
```

## Convention de nommage

- Fichiers tests : `*_spec.lua`
- Mocks : `*_mock.lua`
- Pattern Busted : `_spec%.lua$`

## Méthodologie TDD

1. **Red** : Écrire test qui échoue
2. **Green** : Implémenter fonction minimale qui passe
3. **Refactor** : Améliorer avec confiance (tests passent)

## Ressources

- [Busted Documentation](https://lunarmodules.github.io/busted/)
- [LuaCov Documentation](https://keplerproject.github.io/luacov/)
- [Hammerspoon API](https://www.hammerspoon.org/docs/)
