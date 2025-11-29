-- tests/mocks/hs_mock.lua
-- Mock de l'API Hammerspoon pour tests Busted
-- v1.0.0 | 2025-11-30

local hs_mock = {}

-- Mock logger
hs_mock.logger = {
    new = function(name, level)
        return {
            i = function(...) end,
            w = function(...) end,
            e = function(...) end,
            d = function(...) end,
        }
    end
}

-- Mock screen
hs_mock.screen = {
    allScreens = function()
        return {}
    end,
    primaryScreen = function()
        return {
            name = function() return "Built-in Retina Display" end,
            frame = function() return { x = 0, y = 0, w = 1920, h = 1080 } end,
            fullFrame = function() return { x = 0, y = 0, w = 1920, h = 1080 } end,
            getUUID = function() return "mock-uuid-123" end,
        }
    end,
    mainScreen = function()
        return hs_mock.screen.primaryScreen()
    end,
    watcher = {
        new = function(fn)
            return {
                start = function() return { stop = function() end } end,
                stop = function() end,
            }
        end,
    },
}

-- Mock timer
hs_mock.timer = {
    doAfter = function(delay, fn) return { stop = function() end } end,
    doEvery = function(interval, fn) return { stop = function() end } end,
    delayed = {
        new = function(delay, fn)
            return {
                start = function() end,
                stop = function() end
            }
        end,
    },
}

-- Mock alert
hs_mock.alert = {
    show = function(msg, duration) end,
    defaultStyle = {
        fillColor = { white = 0, alpha = 0.85 },
        strokeColor = { white = 1, alpha = 0.9 },
        strokeWidth = 2,
        textColor = { white = 1, alpha = 1 },
        textFont = "Menlo",
        textSize = 16,
        radius = 10,
    },
}

-- Mock settings
hs_mock.settings = {
    get = function(key) return nil end,
    set = function(key, value) end,
}

-- Mock fs
hs_mock.fs = {
    attributes = function(path) return nil end,
}

-- Mock audiodevice
hs_mock.audiodevice = {
    defaultInputDevice = function() return nil end,
}

-- Mock host
hs_mock.host = {
    idleTime = function() return 0 end,
}

-- Mock application
hs_mock.application = {
    get = function(name) return nil end,
    find = function(bundleID) return nil end,
    enableSpotlightForNameSearches = function(enabled) end,
    launchOrFocusByBundleID = function(bundleID) return true end,
    applicationsForBundleID = function(bundleID) return {} end,
}

-- Mock urlevent
hs_mock.urlevent = {
    openURL = function(url) end,
    bind = function(event, fn) end,
}

-- Mock hotkey
hs_mock.hotkey = {
    bind = function(mods, key, fn) end,
}

-- Mock wifi
hs_mock.wifi = {
    watcher = {
        new = function(fn)
            return {
                watchingFor = function(self, events) return self end,
                start = function() end,
                stop = function() end,
            }
        end,
    },
}

-- Mock network
hs_mock.network = {
    reachability = {
        internet = function()
            return {
                setCallback = function(self, fn) return self end,
                start = function() end,
                stop = function() end,
            }
        end,
        flags = {
            reachable = 1,
        },
    },
}

-- Mock task
hs_mock.task = {
    new = function(cmd, callback, args)
        return {
            start = function() end,
        }
    end,
}

-- Mock notify
hs_mock.notify = {
    new = function(notification)
        return {
            send = function() end,
        }
    end,
}

-- Mock functions
hs_mock.allowAppleScript = function(enabled) end

-- Constantes
hs_mock.configdir = "/Users/test/.hammerspoon"

return hs_mock
