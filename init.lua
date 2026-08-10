-- ============================================================================
-- init.lua — Hammerspoon (2025) • Optimisé et sécurisé
-- Fonctions : SpoonInstall • TimeMachineProgress • Auto-fermeture • DockLock +
--             BetterDisplay • Auto-mute micro (événements) • Flush DNS • Raycast URL
--             Hyper hotkeys • Reload • Toasts fiables
-- Corrections : Toast nil-safe • Watchers cleanup • Bootstrap fixé •
--               Protection devices • Variables locales • Error capture
-- Améliorations : Toasts DNS déclenchement • Écran détecté avec nom •
--                 TimeMachine start/finish • BetterDisplay/DockLock ouverture/fermeture
-- ============================================================================

-------------------------------
-- ⚙️ CONFIGURATION GLOBALE
-------------------------------
local CFG = {
    log_level         = "info",
    idle_limit_s      = 300, -- 5 min avant auto-fermeture
    apps_to_close     = { "Messages", "WhatsApp" },
    virtual_patterns  = { "betterdisplay", "betterdummy", "virtual", "sidecar", "airplay", "duet" },
    settings_key_uuid = "docklock.targetUUID",
    orion_bids        = { "com.kagi.kagimacOS", "com.kagi.kagimacOS.RC" },
    hyper             = { "ctrl", "alt", "cmd", "shift" },

    -- 🔒 SÉCURITÉ: Surfaces d'exécution (Phase 1 Step 2)
    enable_applescript = false,  -- AppleScript désactivé par défaut (sécurité)
    enable_cli         = false,  -- CLI hs non installé automatiquement
    url_action_token   = os.getenv("HS_URL_TOKEN") or nil,  -- Token pour URL actions critiques
}

-- Table centralisation apps (bundle IDs + CLI)
local APP = {
    betterdisplay = { bundle = "com.waydabber.BetterDisplay", name = "BetterDisplay" },
    docklock      = { scheme = "DockLockPlus://", name = "DockLockPlus" },
    raycast       = { bundle = "com.raycast.macos", name = "Raycast" },
    orion         = { bundles = { "com.kagi.kagimacOS", "com.kagi.kagimacOS.RC" }, name = "Orion" },
    brave         = { bundle = "com.brave.Browser", name = "Brave Browser" },
}

local log = hs.logger.new("init", CFG.log_level)
hs.allowAppleScript(CFG.enable_applescript)  -- Conditionnel selon CFG
hs.application.enableSpotlightForNameSearches(true)

-- Module pour centraliser les watchers (évite pollution globale)
local WATCHERS = {
    autoCloser   = nil,
    extDebounce  = nil,
    extWatcher   = nil,
    wifiWatcher  = nil,
    inetWatcher  = nil,
    audioWatcher = false,
}

-------------------------------
-- 🧹 CLEANUP GLOBAL
-------------------------------
-- Fonction cleanup pour arrêt propre des watchers avant reload
local function _cleanup()
    local stopped = {}

    if WATCHERS.autoCloser then
        WATCHERS.autoCloser:stop()
        table.insert(stopped, "autoCloser")
    end
    if WATCHERS.extDebounce then
        WATCHERS.extDebounce:stop()
        table.insert(stopped, "extDebounce")
    end
    if WATCHERS.extWatcher then
        WATCHERS.extWatcher:stop()
        table.insert(stopped, "extWatcher")
    end
    if WATCHERS.wifiWatcher then
        WATCHERS.wifiWatcher:stop()
        table.insert(stopped, "wifiWatcher")
    end
    if WATCHERS.inetWatcher then
        WATCHERS.inetWatcher:stop()
        table.insert(stopped, "inetWatcher")
    end
    if WATCHERS.micPollTimer then
        WATCHERS.micPollTimer:stop()
        table.insert(stopped, "micPollTimer")
    end

    -- Claude Sleep Protection cleanup
    if CLAUDE and CLAUDE.pollTimer then
        CLAUDE.pollTimer:stop()
        table.insert(stopped, "claudePollTimer")
    end
    if CLAUDE and CLAUDE.sleepWatcher then
        CLAUDE.sleepWatcher:stop()
        table.insert(stopped, "claudeSleepWatcher")
    end
    if CLAUDE and CLAUDE.menubar then
        CLAUDE.menubar:delete()
    end
    -- Reset caffeinate state
    pcall(function()
        hs.caffeinate.set("displayIdle", false)
        hs.caffeinate.set("systemIdle", false)
    end)

    log.i("Cleanup: " .. #stopped .. " watchers arrêtés")
    return stopped
end

-------------------------------
-- 🔔 TOASTS (style + helper) - CORRIGÉ + DEBOUNCE
-------------------------------
-- Configuration du style par défaut
hs.alert.defaultStyle.fillColor = { white = 0, alpha = 0.85 }
hs.alert.defaultStyle.strokeColor = { white = 1, alpha = 0.9 }
hs.alert.defaultStyle.strokeWidth = 2
hs.alert.defaultStyle.textColor = { white = 1, alpha = 1 }
hs.alert.defaultStyle.textFont = "Menlo"
hs.alert.defaultStyle.textSize = 16
hs.alert.defaultStyle.radius = 10

-- Table de debounce pour éviter spam (key → {msg, timer})
local TOAST_DEBOUNCE = {}
local TOAST_DEBOUNCE_DELAY = 0.1  -- 100ms consolidation

local function toast(msg, sec, screen, key)
    local message = tostring(msg or "")
    local duration = tonumber(sec) or 1.4
    local debounce_key = key or message  -- Par défaut, utiliser le message comme clé

    -- Annuler le timer précédent pour cette clé
    if TOAST_DEBOUNCE[debounce_key] then
        TOAST_DEBOUNCE[debounce_key].timer:stop()
    end

    -- Créer nouveau timer debounced
    TOAST_DEBOUNCE[debounce_key] = {
        msg = message,
        timer = hs.timer.doAfter(TOAST_DEBOUNCE_DELAY, function()
            local success, err = pcall(function()
                hs.alert.show(message, duration)
            end)

            if not success then
                log.w("Toast échec: " .. message .. " | " .. tostring(err))
            end

            TOAST_DEBOUNCE[debounce_key] = nil  -- Cleanup
        end)
    }
end

-------------------------------
-- 🧩 SPOONINSTALL & TimeMachineProgress - AMÉLIORÉ avec retry (Phase 2 Step 5)
-------------------------------
local spoonsPath = hs.configdir .. "/Spoons"
local spoonInstallPath = spoonsPath .. "/SpoonInstall.spoon"
local TM = { retryTimer = nil, retryCount = 0, maxRetries = 5, retryInterval = 300 }  -- 5 min

local function setupSpoonInstall()
    if not hs.fs.attributes(spoonInstallPath) then
        log.e("SpoonInstall non trouvé dans " .. spoonInstallPath)
        toast("❌ SpoonInstall manquant - installation manuelle requise", 3)
        return false
    end

    local ok, err = pcall(hs.loadSpoon, "SpoonInstall")
    if not ok or not spoon.SpoonInstall then
        log.e("Impossible de charger SpoonInstall: " .. tostring(err))
        toast("❌ SpoonInstall erreur de chargement", 3)
        return false
    end

    log.i("SpoonInstall chargé avec succès")
    toast("✅ SpoonInstall OK", 1)
    return true
end

local function setupTimeMachine()
    -- Arrêter retry timer si existant
    if TM.retryTimer then
        TM.retryTimer:stop()
        TM.retryTimer = nil
    end

    -- Tenter chargement
    if not setupSpoonInstall() then
        -- Retry si sous limite
        if TM.retryCount < TM.maxRetries then
            TM.retryCount = TM.retryCount + 1
            log.w(string.format("TimeMachine setup échec, retry %d/%d dans %ds",
                  TM.retryCount, TM.maxRetries, TM.retryInterval))

            TM.retryTimer = hs.timer.doAfter(TM.retryInterval, setupTimeMachine)
        else
            log.e("TimeMachine setup abandonné après " .. TM.maxRetries .. " tentatives")
            toast("❌ TimeMachine setup abandonné", 2)
        end
        return false
    end

    -- Charger TimeMachineProgress
    local ok, err = pcall(hs.loadSpoon, "TimeMachineProgress")
    if ok and spoon.TimeMachineProgress then
        spoon.TimeMachineProgress:start()
        log.i("TimeMachineProgress configuré avec succès")
        toast("✅ TimeMachine Monitor actif", 1)
        TM.retryCount = 0  -- Reset compteur succès
        return true
    else
        log.w("TimeMachineProgress non disponible: " .. tostring(err))
        toast("⚠️ TimeMachine spoon non disponible", 1.5)

        -- Retry si sous limite
        if TM.retryCount < TM.maxRetries then
            TM.retryCount = TM.retryCount + 1
            log.w(string.format("TimeMachine spoon retry %d/%d dans %ds",
                  TM.retryCount, TM.maxRetries, TM.retryInterval))

            TM.retryTimer = hs.timer.doAfter(TM.retryInterval, setupTimeMachine)
        end
        return false
    end
end

-- Lancement initial
setupTimeMachine()

-------------------------------
-- 🔒 Auto-fermeture (inactivité)
-------------------------------
if WATCHERS.autoCloser then
    WATCHERS.autoCloser:stop(); WATCHERS.autoCloser = nil
end
WATCHERS.autoCloser = hs.timer.doEvery(60, function()
    if hs.host.idleTime() < CFG.idle_limit_s then return end
    for _, name in ipairs(CFG.apps_to_close) do
        local a = hs.application.get(name)
        if a then
            log.i(("Fermeture %s pour inactivité"):format(name)); a:kill()
        end
    end
end)

hs.hotkey.bind(CFG.hyper, "Q", function()
    for _, name in ipairs(CFG.apps_to_close) do
        local a = hs.application.get(name)
        if a then a:kill() end
    end
    toast("Apps sensibles fermées", 1)
end)

-------------------------------
-- 🖥️ DockLock + BetterDisplay - AMÉLIORÉ
-------------------------------
local dlog = hs.logger.new("DockLock", "info")

local function _isBuiltin(s)
    local n = s:name() or ""
    return n:match("Built%-in") or n:match("Retina") or n:match("Liquid")
end

local function _isVirtual(s)
    local n = (s:name() or ""):lower()
    for _, pat in ipairs(CFG.virtual_patterns) do
        if n:find(pat, 1, true) then return true end
    end
    return false
end

local function _externals()
    local t = {}
    for _, s in ipairs(hs.screen.allScreens()) do
        if not _isBuiltin(s) and not _isVirtual(s) then t[#t + 1] = s end
    end
    return t
end

local function _bestExternal()
    local best, area = nil, -1
    for _, s in ipairs(_externals()) do
        local f = s:fullFrame()
        local a = f.w * f.h
        if a > area then best, area = s, a end
    end
    return best
end

local function _center(s)
    local f = s:frame()
    return math.floor(f.x + f.w / 2), math.floor(f.y + f.h / 2)
end

local function _dl(cmd) pcall(function() hs.urlevent.openURL("DockLockPlus://" .. cmd) end) end

local function _enableDockOn(s)
    _dl("enableDockLock"); _dl("disableDockFollowsMouse")
    local x, y = _center(s)
    _dl(("moveToDisplay?x=%d&y=%d"):format(x, y))
    _dl(("enableDockLockOnDisplay?x=%d&y=%d"):format(x, y))
end

local function _bdRunning()
    return hs.application.get("BetterDisplay") or hs.application.find("com.waydabber.BetterDisplay")
end

-- AMÉLIORÉ: Toasts nommés pour BetterDisplay
local function _launchBD(s)
    local screenName = s:name() or "Unknown"

    if _bdRunning() then
        return
    end

    local ok = pcall(hs.application.launchOrFocusByBundleID, "com.waydabber.BetterDisplay")
    if not ok then
        log.e("Échec lancement BetterDisplay")
        toast("❌ BetterDisplay intro unavailable", 1.4, s)
        return
    end

    hs.timer.doAfter(0.6, function()
        if _bdRunning() then
            toast("📺 BetterDisplay ouvert (" .. screenName .. ")", 1.2, s)
            log.i("BetterDisplay lancé pour: " .. screenName)
        else
            toast("❌ BetterDisplay échec", 1.4, s)
        end
    end)
end

local function _quitBD(s)
    local a = hs.application.get("BetterDisplay") or hs.application.find("com.waydabber.BetterDisplay")
    if not a then
        return
    end

    local ok = pcall(function() a:kill() end)
    if not ok then
        log.e("Échec fermeture BetterDisplay")
        toast("❌ Fermeture BetterDisplay échec", 1.4, s)
        return
    end

    hs.timer.doAfter(0.6, function()
        if not _bdRunning() then
            toast("📺 BetterDisplay fermé", 1.2, s)
            log.i("BetterDisplay fermé")
        else
            toast("❌ Fermeture BetterDisplay échouée", 1.4, s)
        end
    end)
end

-- Fonction générique pour déplacer fenêtres (Phase 2 Step 6)
local function _moveWindowsForBundleIDs(bundle_ids, target)
    local moved = 0
    for _, bid in ipairs(bundle_ids) do
        for _, app in ipairs(hs.application.applicationsForBundleID(bid) or {}) do
            for _, w in ipairs(app:allWindows()) do
                if w:isStandard() and w:isVisible() then
                    w:moveToScreen(target, true)
                    moved = moved + 1
                end
            end
        end
    end
    return moved
end

-- Backward compatible wrapper pour Orion
local function _moveOrionWindows(target)
    return _moveWindowsForBundleIDs(APP.orion.bundles, target)
end

-- Support Brave Browser (Phase 2 Step 6)
local function _moveBraveWindows(target)
    return _moveWindowsForBundleIDs({ APP.brave.bundle }, target)
end

local STATE = { attached = nil }

-- Écran externe: activer BetterDisplay à la demande, puis déplacer les fenêtres.
local function _onAttach()
    local tgt = _bestExternal() or hs.screen.primaryScreen()
    local screenName = tgt:name() or "Externe"

    -- Sauvegarder UUID pour référence
    if tgt and tgt.getUUID then hs.settings.set(CFG.settings_key_uuid, tgt:getUUID()) end

    toast("🔌 Écran connecté: " .. screenName, 1.2, tgt)
    dlog.i("Attach: écran externe détecté - " .. screenName)

    _launchBD(tgt)
    _enableDockOn(tgt)

    -- Déplacer fenêtres navigateurs vers écran externe
    local movedOrion = _moveOrionWindows(tgt)
    local movedBrave = _moveBraveWindows(tgt)
    local totalMoved = movedOrion + movedBrave

    if totalMoved > 0 then
        toast(("🌐 Navigateurs → %s (%d)"):format(screenName, totalMoved), 1, tgt)
        dlog.i(("Fenêtres déplacées: Orion=%d, Brave=%d"):format(movedOrion, movedBrave))
    end
end

local function _onDetach()
    toast("🔌 Écran débranché", 1)
    dlog.i("Detach: écran externe déconnecté")
    _dl("disableDockLock")
    hs.timer.doAfter(0.1, function() _dl("quit") end)
    _quitBD(hs.screen.mainScreen())
end

-- AMÉLIORÉ: Paramètre force pour bootstrap (Phase 3 Step 8)
local function _handleScreens(force)
    local now = _bestExternal() ~= nil

    -- Bootstrap initial: appliquer l'état réel pour éviter un BetterDisplay résiduel.
    if STATE.attached == nil then
        if force and now then
            _onAttach()  -- Force activation DockLock au démarrage
            dlog.i("Bootstrap: DockLock forcé (écran externe déjà présent)")
        elseif force and not now and _bdRunning() then
            _quitBD(hs.screen.mainScreen())
            dlog.i("Bootstrap: BetterDisplay fermé (aucun écran externe)")
        end
        if force and not now then
            _dl("disableDockLock")
            hs.timer.doAfter(0.1, function() _dl("quit") end)
            dlog.i("Bootstrap: DockLock Plus fermé (aucun écran externe)")
        end
        STATE.attached = now
        return
    end

    -- Changements d'état normaux (attach/detach)
    if now ~= STATE.attached then
        (now and _onAttach or _onDetach)()
        STATE.attached = now
    end
end

if WATCHERS.extDebounce then
    WATCHERS.extDebounce:stop(); WATCHERS.extDebounce = nil
end
WATCHERS.extDebounce = hs.timer.delayed.new(0.3, _handleScreens)

if WATCHERS.extWatcher then
    WATCHERS.extWatcher:stop(); WATCHERS.extWatcher = nil
end
WATCHERS.extWatcher = hs.screen.watcher.new(function() WATCHERS.extDebounce:start() end):start()

hs.hotkey.bind(CFG.hyper, "L", function()
    local tgt = _bestExternal() or hs.screen.primaryScreen()
    _enableDockOn(tgt); toast("🔒 DockLock: ON", 1, tgt)
end)

hs.hotkey.bind(CFG.hyper, "K", function()
    _dl("disableDockLock"); hs.timer.doAfter(0.1, function() _dl("quit") end)
    toast("🔓 DockLock: OFF", 1)
end)

-------------------------------
-- 🎤 Micro : auto-mute par polling timer (Phase 3 Step 7)
-------------------------------
-- Polling timer = plus robuste que watchers événements
-- Détecte changements device automatiquement
-- Réduit complexité code (-75 lignes!)
local MIC = {
    pollTimer = nil,
    lastDeviceUID = nil,
    lastBusy = nil,
    lastMuted = nil,
    pollInterval = 1.5,  -- 1.5 secondes
}

local function _curMic()
    return hs.audiodevice.defaultInputDevice()
end

local function _setMute(should_mute, reason)
    local m = _curMic()
    if not m then
        return
    end

    local current_muted = m:inputMuted()
    if current_muted ~= should_mute then
        m:setInputMuted(should_mute)
        -- Toast uniquement si changement réel
        toast(should_mute and "🔇 Micro muet" or "🔊 Micro actif", 0.6, nil, "mic_status")
        log.i(string.format("Micro %s (%s)", should_mute and "muted" or "active", reason))
    end

    MIC.lastMuted = should_mute
end

local function _micPoll()
    local m = _curMic()

    -- Détection changement de device
    local currentUID = m and m:uid() or nil
    if currentUID ~= MIC.lastDeviceUID then
        MIC.lastDeviceUID = currentUID
        MIC.lastBusy = nil  -- Force re-check après changement device
        log.i("Micro device changé: " .. tostring(currentUID))
    end

    if not m then
        return  -- Pas de micro, rien à faire
    end

    -- Vérifier si micro utilisé
    local ok, busy = pcall(function() return m:inUse() end)
    if not ok then
        busy = false  -- Fallback si inUse() non disponible
    end

    -- Transition d'état uniquement
    if busy ~= MIC.lastBusy then
        _setMute(not busy, busy and "app started" or "app stopped")
        MIC.lastBusy = busy
    end
end

-- Arrêter timer précédent si existant
if WATCHERS.micPollTimer then
    WATCHERS.micPollTimer:stop()
    WATCHERS.micPollTimer = nil
end

-- Démarrer polling timer
WATCHERS.micPollTimer = hs.timer.doEvery(MIC.pollInterval, _micPoll)
log.i(string.format("Micro polling timer démarré (%.1fs interval)", MIC.pollInterval))

-- Poll initial immédiat
_micPoll()

-------------------------------
-- 🌐 DNS : flush + hotkey - AMÉLIORÉ avec toast + sudo fallback (Phase 2 Step 4)
-------------------------------
--[[
  CONFIGURATION SUDO PASSWORDLESS (recommandé):
  Pour éviter les prompts mot de passe, créer /etc/sudoers.d/hammerspoon:

    # Hammerspoon DNS flush passwordless
    %admin ALL=(ALL) NOPASSWD: /usr/bin/dscacheutil -flushcache
    %admin ALL=(ALL) NOPASSWD: /usr/bin/killall -HUP mDNSResponder

  Tester: sudo -n /usr/bin/dscacheutil -flushcache (pas de prompt = OK)

  Si sudo passwordless non configuré, fallback automatique sans sudo
  (moins performant mais fonctionnel).
]]--
local DNS = { debounce = nil, quiet = 1.5, failCount = 0, lastReason = nil, useSudo = true }

local function _run(cmd, args, cb, retries)
    retries = retries or 0
    hs.task.new(cmd, function(code, stdOut, stdErr)
        if code ~= 0 then
            log.w(string.format("Commande %s échec (code %d): %s", cmd, code, stdErr))
            if retries < 2 then
                log.i("Retry DNS flush (" .. (retries + 1) .. "/2)")
                hs.timer.doAfter(0.5, function()
                    _run(cmd, args, cb, retries + 1)
                end)
                return
            end
        end
        cb(code == 0)
    end, args):start()
end

local function flushDNS(reason)
    -- Fonction interne qui tente flush avec ou sans sudo
    local function tryFlush(use_sudo)
        local mode = use_sudo and "sudo" or "direct"

        local cmd1, args1
        if use_sudo then
            cmd1, args1 = "/usr/bin/sudo", { "-n", "/usr/bin/dscacheutil", "-flushcache" }
        else
            cmd1, args1 = "/usr/bin/dscacheutil", { "-flushcache" }
        end

        _run(cmd1, args1, function(ok1)
            local cmd2, args2
            if use_sudo then
                cmd2, args2 = "/usr/bin/sudo", { "-n", "/usr/bin/killall", "-HUP", "mDNSResponder" }
            else
                cmd2, args2 = "/usr/bin/killall", { "-HUP", "mDNSResponder" }
            end

            _run(cmd2, args2, function(ok2)
                if ok1 and ok2 then
                    toast(string.format("🌐 DNS flush [%s] (%s)", mode, reason), 1)
                    log.i(string.format("DNS flush réussi [%s]: %s", mode, reason))
                    DNS.failCount = 0
                elseif use_sudo and DNS.useSudo then
                    -- Échec avec sudo → tenter fallback sans sudo
                    log.w("DNS flush sudo échec, tentative fallback sans sudo")
                    DNS.useSudo = false  -- Désactiver sudo pour prochaines fois
                    tryFlush(false)
                else
                    DNS.failCount = DNS.failCount + 1
                    toast(string.format("❌ DNS flush [%s] (%s) #%d", mode, reason, DNS.failCount), 1.4)
                    log.e(string.format("DNS flush échec [%s]: %s (total: %d)", mode, reason, DNS.failCount))

                    if DNS.failCount >= 3 then
                        hs.notify.new({
                            title = "Hammerspoon - DNS Flush",
                            informativeText = "3+ échecs consécutifs. Vérifier sudo passwordless config ou permissions.",
                            withdrawAfter = 5
                        }):send()
                    end
                end
            end)
        end)
    end

    tryFlush(DNS.useSudo)
end

local function _debounceDNS(reason)
    DNS.lastReason = reason
    if DNS.debounce then DNS.debounce:stop() end
    DNS.debounce = hs.timer.doAfter(DNS.quiet, function() flushDNS(reason) end)
end

if WATCHERS.wifiWatcher then
    WATCHERS.wifiWatcher:stop(); WATCHERS.wifiWatcher = nil
end
WATCHERS.wifiWatcher = hs.wifi.watcher.new(function(_, evt)
    if evt == "SSIDChange" or evt == "linkChange" or evt == "powerChange" then
        _debounceDNS("Wi-Fi:" .. evt)
    end
end):watchingFor({ "SSIDChange", "linkChange", "powerChange" }):start()

if WATCHERS.inetWatcher then
    WATCHERS.inetWatcher:stop(); WATCHERS.inetWatcher = nil
end
WATCHERS.inetWatcher = hs.network.reachability.internet():setCallback(function(_, flags)
    local up = (flags & hs.network.reachability.flags.reachable) > 0
    _debounceDNS(up and "Internet:up" or "Internet:down")
end):start()

hs.hotkey.bind(CFG.hyper, "N", function() flushDNS("manuel") end)

-------------------------------
-- ☕ Claude Code Sleep Protection
-------------------------------
--[[
  Empêche la mise en veille quand Claude Code est actif.
  - Polling toutes les 30s pour détecter process claude
  - Menubar indicator (☕ = sleep bloqué)
  - Alerte sonore si tentative de sleep avec Claude actif
  - Auto-désactivation quand Claude fermé
]]--

local CLAUDE = {
    pollTimer = nil,
    pollInterval = 30,        -- Vérifier toutes les 30s
    menubar = nil,
    sleepWatcher = nil,
    isBlocking = false,
    processPatterns = {
        "claude",             -- Claude Code CLI
        "claude%-code",       -- Variante avec tiret
    },
}

-- Détecte si un process Claude est actif
local function _claudeRunning()
    for _, pattern in ipairs(CLAUDE.processPatterns) do
        local output, status = hs.execute("pgrep -f '" .. pattern .. "' 2>/dev/null")
        if status and output and output ~= "" then
            return true
        end
    end
    return false
end

-- Met à jour l'état caffeinate + menubar
local function _updateClaudeProtection()
    local running = _claudeRunning()

    if running and not CLAUDE.isBlocking then
        -- Activer protection
        hs.caffeinate.set("displayIdle", true)
        hs.caffeinate.set("systemIdle", true)
        CLAUDE.isBlocking = true

        if CLAUDE.menubar then
            CLAUDE.menubar:setTitle("☕")
            CLAUDE.menubar:setTooltip("Sleep bloqué — Claude Code actif")
        end

        toast("☕ Sleep bloqué (Claude actif)", 1.2, nil, "claude_sleep")
        log.i("Claude Code détecté — sleep bloqué")

    elseif not running and CLAUDE.isBlocking then
        -- Désactiver protection
        hs.caffeinate.set("displayIdle", false)
        hs.caffeinate.set("systemIdle", false)
        CLAUDE.isBlocking = false

        if CLAUDE.menubar then
            CLAUDE.menubar:setTitle("")
            CLAUDE.menubar:setTooltip("")
        end

        toast("😴 Sleep autorisé (Claude fermé)", 1.2, nil, "claude_sleep")
        log.i("Claude Code fermé — sleep autorisé")
    end
end

-- Watcher pour intercepter tentative de sleep
local function _setupSleepWatcher()
    if CLAUDE.sleepWatcher then
        CLAUDE.sleepWatcher:stop()
        CLAUDE.sleepWatcher = nil
    end

    CLAUDE.sleepWatcher = hs.caffeinate.watcher.new(function(event)
        if event == hs.caffeinate.watcher.systemWillSleep then
            if _claudeRunning() then
                -- Annuler le sleep
                hs.caffeinate.declareUserActivity()

                -- Alerte visuelle + sonore
                toast("⚠️ CLAUDE CODE ACTIF — Sleep annulé!", 4, nil, "claude_warning")
                hs.sound.getByName("Basso"):play()

                -- Notification système
                hs.notify.new({
                    title = "Hammerspoon — Claude Code",
                    informativeText = "Mise en veille bloquée. Sauvegarde ta session avant de fermer.",
                    withdrawAfter = 10
                }):send()

                log.w("Tentative sleep bloquée — Claude Code actif")
            end
        end
    end):start()
end

-- Initialisation
local function _initClaudeProtection()
    -- Menubar
    CLAUDE.menubar = hs.menubar.new()
    if CLAUDE.menubar then
        CLAUDE.menubar:setTitle("")
        CLAUDE.menubar:setClickCallback(function()
            local status = CLAUDE.isBlocking
                and "☕ Sleep BLOQUÉ (Claude actif)"
                or "😴 Sleep autorisé"
            toast(status, 1.5, nil, "claude_status")
        end)
    end

    -- Sleep watcher
    _setupSleepWatcher()

    -- Polling timer
    if CLAUDE.pollTimer then
        CLAUDE.pollTimer:stop()
        CLAUDE.pollTimer = nil
    end
    CLAUDE.pollTimer = hs.timer.doEvery(CLAUDE.pollInterval, _updateClaudeProtection)

    -- Check initial
    _updateClaudeProtection()

    log.i(string.format("Claude Sleep Protection activé (poll: %ds)", CLAUDE.pollInterval))
end

-- Démarrage
_initClaudeProtection()

-- Hotkey pour toggle manuel (Hyper+C)
hs.hotkey.bind(CFG.hyper, "C", function()
    if CLAUDE.isBlocking then
        -- Force désactivation
        hs.caffeinate.set("displayIdle", false)
        hs.caffeinate.set("systemIdle", false)
        CLAUDE.isBlocking = false
        if CLAUDE.menubar then CLAUDE.menubar:setTitle("") end
        toast("😴 Sleep forcé (manuel)", 1.2)
        log.i("Claude protection désactivée manuellement")
    else
        -- Force activation
        hs.caffeinate.set("displayIdle", true)
        hs.caffeinate.set("systemIdle", true)
        CLAUDE.isBlocking = true
        if CLAUDE.menubar then CLAUDE.menubar:setTitle("☕") end
        toast("☕ Sleep bloqué (manuel)", 1.2)
        log.i("Claude protection activée manuellement")
    end
end)

-------------------------------
-- 🔗 Raycast ⇄ Hammerspoon (URL + CLI) - SÉCURISÉ (Phase 3 Step 9)
-------------------------------
local function _trim(s) return (s or ""):gsub("^%s+", ""):gsub("%s+$", "") end

-- Table actions avec metadata de risque (low/medium/high/critical)
local URL_ACTIONS = {
    -- low: Actions informatives, pas de side-effects critiques
    alert = {
        risk = "low",
        fn = function(params)
            toast(_trim(params.text) ~= "" and _trim(params.text) or "OK", 1)
        end,
    },

    -- medium: Actions système réversibles
    docklock_on = {
        risk = "medium",
        fn = function()
            _dl("enableDockLock")
        end,
    },
    docklock_off = {
        risk = "medium",
        fn = function()
            _dl("disableDockLock")
        end,
    },
    orion_to_external = {
        risk = "medium",
        fn = function()
            local tgt = _bestExternal()
            if tgt then
                local moved = _moveOrionWindows(tgt)
                toast(("🌐 Orion → externe (%d)"):format(moved), 1, tgt)
            end
        end,
    },
    brave_to_external = {
        risk = "medium",
        fn = function()
            local tgt = _bestExternal()
            if tgt then
                local moved = _moveBraveWindows(tgt)
                toast(("🦁 Brave → externe (%d)"):format(moved), 1, tgt)
            end
        end,
    },

    -- high: Actions système avec effets réseau/cache
    dns_flush = {
        risk = "high",
        fn = function()
            flushDNS("raycast")
        end,
    },

    -- EXEMPLES critical (désactivés, pour référence future):
    -- reload_config = { risk = "critical", fn = function() hs.reload() end },
    -- quit_hammerspoon = { risk = "critical", fn = function() hs.application.get("Hammerspoon"):kill() end },
}

-- Validation token pour actions high/critical
local function _validateToken(provided_token, required_risk)
    -- Actions low/medium: pas de token requis
    if required_risk == "low" or required_risk == "medium" then
        return true
    end

    -- Actions high/critical: token obligatoire
    local expected_token = CFG.url_action_token
    if not expected_token or expected_token == "" then
        log.w("Token URL actions non configuré (HS_URL_TOKEN) - actions high/critical refusées")
        return false
    end

    return provided_token == expected_token
end

-- Gestionnaire URL avec sécurité (remplace anciens bindings alert + run)
hs.urlevent.bind("run", function(_, params)
    local action_name = _trim(params.name)
    local action = URL_ACTIONS[action_name]

    -- Action inconnue
    if not action then
        toast("❌ Action inconnue: " .. action_name, 1.5)
        log.w("URL action inconnue: " .. action_name)
        return
    end

    -- Validation token selon niveau de risque
    local provided_token = _trim(params.token)
    if not _validateToken(provided_token, action.risk) then
        toast(string.format("🔒 '%s' refusée (token)", action_name), 1.8)
        log.e(string.format("URL action '%s' refusée: token invalide (risk=%s)", action_name, action.risk))

        -- Notification critique si high/critical refusé
        if action.risk == "high" or action.risk == "critical" then
            hs.notify.new({
                title = "Hammerspoon - Sécurité URL",
                informativeText = string.format("Tentative accès non autorisé: %s", action_name),
                withdrawAfter = 5
            }):send()
        end
        return
    end

    -- Exécution avec logging sécurité
    log.i(string.format("URL action '%s' (risk=%s) - Autorisée", action_name, action.risk))

    local ok, err = pcall(function()
        action.fn(params)
    end)

    if not ok then
        toast(string.format("❌ Erreur '%s': %s", action_name, tostring(err)), 2)
        log.e(string.format("URL action '%s' échec: %s", action_name, tostring(err)))
    end
end)

-- CLI Installation conditionnelle (Phase 1 Step 2)
if CFG.enable_cli then
    pcall(function()
        local ok, ipc = pcall(require, "hs.ipc")
        if ok and ipc and ipc.cliInstall then
            ipc.cliInstall()
            log.i("CLI hs installé")
        end
    end)
else
    log.i("CLI hs désactivé (CFG.enable_cli=false)")
end

-- Hotkey pour installer CLI manuellement (Hyper+I)
hs.hotkey.bind(CFG.hyper, "I", function()
    if hs.fs.attributes("/usr/local/bin/hs") then
        toast("✅ CLI hs déjà installé", 1)
        return
    end

    local ok, ipc = pcall(require, "hs.ipc")
    if ok and ipc and ipc.cliInstall then
        ipc.cliInstall()
        toast("✅ CLI hs installé", 1.2)
        log.i("CLI hs installé manuellement via Hyper+I")
    else
        toast("❌ Installation CLI impossible", 1.4)
        log.e("Installation CLI échec")
    end
end)

-------------------------------
-- 🔁 Reload + diagnostics
-------------------------------
hs.hotkey.bind(CFG.hyper, "R", function()
    local stopped = _cleanup()
    toast("Cleanup: " .. #stopped .. " watchers", 0.5)
    hs.timer.doAfter(0.3, function()
        toast("Reload…", 0.5)
        hs.reload()
    end)
end)

hs.hotkey.bind(CFG.hyper, "Z", function()
    toast("Hotkeys OK ✅", 0.8)
end)

-- 🩺 Diagnostic complet (Phase 1 Step 3)
hs.hotkey.bind(CFG.hyper, "D", function()
    local diag = {}
    table.insert(diag, "=== HAMMERSPOON DIAGNOSTICS ===\n")

    -- Apps critiques
    table.insert(diag, "📱 Applications:")
    for key, app in pairs(APP) do
        local running = false
        if app.bundle then
            running = hs.application.get(app.name) or hs.application.find(app.bundle)
        end
        local status = running and "✅ Running" or "❌ Not running"
        table.insert(diag, string.format("  %s: %s", app.name, status))
    end

    -- Écrans
    table.insert(diag, "\n🖥️  Écrans:")
    local screens = hs.screen.allScreens()
    for i, s in ipairs(screens) do
        local uuid = s.getUUID and s:getUUID() or "N/A"
        local name = s:name() or "Unknown"
        local isBuiltin = _isBuiltin(s) and "Built-in" or "External"
        local isVirtual = _isVirtual(s) and "Virtual" or "Physical"
        table.insert(diag, string.format("  [%d] %s (%s, %s)", i, name, isBuiltin, isVirtual))
        table.insert(diag, string.format("      UUID: %s", uuid))
    end

    -- DockLock saved UUID
    local savedUUID = hs.settings.get(CFG.settings_key_uuid) or "None"
    table.insert(diag, string.format("\n🔒 DockLock Saved UUID: %s", savedUUID))

    -- Micro
    table.insert(diag, "\n🎤 Microphone:")
    local mic = _curMic()
    if mic then
        local muted = mic:inputMuted() and "Muted" or "Active"
        local ok, inUse = pcall(function() return mic:inUse() end)
        local usage = ok and (inUse and "In Use" or "Idle") or "Unknown"
        table.insert(diag, string.format("  %s - %s (%s)", mic:name(), muted, usage))
    else
        table.insert(diag, "  ❌ No microphone found")
    end

    -- Sécurité
    table.insert(diag, "\n🔒 Security Flags:")
    table.insert(diag, string.format("  AppleScript: %s", CFG.enable_applescript and "Enabled ⚠️" or "Disabled ✅"))
    table.insert(diag, string.format("  CLI: %s", CFG.enable_cli and "Enabled" or "Disabled"))
    table.insert(diag, string.format("  URL Token: %s", CFG.url_action_token and "Configured ✅" or "Not set ⚠️"))

    -- CLI binary
    local cli_exists = hs.fs.attributes("/usr/local/bin/hs") and "Installed ✅" or "Not installed ❌"
    table.insert(diag, string.format("  CLI Binary: %s", cli_exists))

    -- Watchers status
    table.insert(diag, "\n⏱️  Watchers Status:")
    local watcherStatus = {
        { name = "autoCloser", ref = WATCHERS.autoCloser },
        { name = "extDebounce", ref = WATCHERS.extDebounce },
        { name = "extWatcher", ref = WATCHERS.extWatcher },
        { name = "wifiWatcher", ref = WATCHERS.wifiWatcher },
        { name = "inetWatcher", ref = WATCHERS.inetWatcher },
        { name = "micPollTimer", ref = WATCHERS.micPollTimer },
        { name = "claudePollTimer", ref = CLAUDE and CLAUDE.pollTimer },
        { name = "claudeSleepWatcher", ref = CLAUDE and CLAUDE.sleepWatcher },
    }
    for _, w in ipairs(watcherStatus) do
        local status = w.ref and "✅ Active" or "❌ Inactive"
        table.insert(diag, string.format("  %s: %s", w.name, status))
    end

    -- Claude Sleep Protection status
    table.insert(diag, "\n☕ Claude Sleep Protection:")
    if CLAUDE then
        local blocking = CLAUDE.isBlocking and "✅ Sleep BLOQUÉ" or "😴 Sleep autorisé"
        table.insert(diag, string.format("  État: %s", blocking))
        table.insert(diag, string.format("  Poll interval: %ds", CLAUDE.pollInterval))
    else
        table.insert(diag, "  ❌ Non initialisé")
    end

    -- Output
    local output = table.concat(diag, "\n")
    print(output)
    toast("📊 Diagnostics → Console", 1.5)
    log.i("Diagnostics executed")
end)

-------------------------------
-- 🚀 Bootstrap initial
-------------------------------
-- AMÉLIORÉ: force=true garantit activation DockLock si écran externe déjà présent (Phase 3 Step 8)
do
    _handleScreens(true)
end

hs.timer.doAfter(0.5, function()
    toast("Hammerspoon prêt ✅", 1)
    log.i("Hammerspoon initialisé - Phase 1 + Phase 4 appliquées")
end)
