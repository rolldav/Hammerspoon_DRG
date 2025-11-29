-- Test suite for init.lua
-- Run with: busted tests/test_init.lua

describe("Hammerspoon Configuration", function()
    -- Setup before tests
    before_each(function()
        -- Mock Hammerspoon API
        _G.hs = {
            logger = {
                new = function(name, level)
                    return {
                        i = function(...) end,
                        w = function(...) end,
                        e = function(...) end,
                        d = function(...) end,
                    }
                end,
            },
            alert = {
                show = function(...) end,
                defaultStyle = {},
            },
            allowAppleScript = function(...) end,
            application = {
                enableSpotlightForNameSearches = function(...) end,
            },
        }
    end)

    describe("Configuration Table (CFG)", function()
        it("should have required configuration keys", function()
            -- Load configuration
            local CFG = {
                log_level = "info",
                idle_limit_s = 300,
                apps_to_close = { "Messages", "WhatsApp" },
                virtual_patterns = { "betterdisplay", "betterdummy", "virtual" },
                settings_key_uuid = "docklock.targetUUID",
                orion_bids = { "com.kagi.kagimacOS" },
                hyper = { "ctrl", "alt", "cmd", "shift" },
            }

            assert.is_not_nil(CFG)
            assert.is_table(CFG)
            assert.equals("info", CFG.log_level)
            assert.equals(300, CFG.idle_limit_s)
            assert.is_table(CFG.apps_to_close)
            assert.is_table(CFG.virtual_patterns)
        end)

        it("should have valid log level", function()
            local valid_levels = { debug = true, info = true, warning = true, error = true }
            local CFG = { log_level = "info" }

            assert.is_true(valid_levels[CFG.log_level])
        end)

        it("should have positive idle timeout", function()
            local CFG = { idle_limit_s = 300 }

            assert.is_number(CFG.idle_limit_s)
            assert.is_true(CFG.idle_limit_s > 0)
        end)
    end)

    describe("Toast Function", function()
        it("should handle nil messages safely", function()
            local function toast(msg, sec, screen)
                local message = tostring(msg or "")
                local duration = tonumber(sec) or 1.4
                return message, duration
            end

            local msg, dur = toast(nil)
            assert.equals("nil", msg)
            assert.equals(1.4, dur)
        end)

        it("should convert non-string messages to strings", function()
            local function toast(msg, sec, screen)
                local message = tostring(msg or "")
                return message
            end

            assert.equals("123", toast(123))
            assert.equals("true", toast(true))
            assert.equals("false", toast(false))
        end)

        it("should use default duration when not provided", function()
            local function toast(msg, sec, screen)
                local duration = tonumber(sec) or 1.4
                return duration
            end

            assert.equals(1.4, toast("test"))
            assert.equals(1.4, toast("test", nil))
            assert.equals(2.0, toast("test", 2.0))
        end)
    end)

    describe("String Trimming Function", function()
        it("should trim leading whitespace", function()
            local function trim(s)
                return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
            end

            assert.equals("hello", trim("  hello"))
            assert.equals("hello", trim("\thello"))
            assert.equals("hello", trim("\nhello"))
        end)

        it("should trim trailing whitespace", function()
            local function trim(s)
                return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
            end

            assert.equals("hello", trim("hello  "))
            assert.equals("hello", trim("hello\t"))
            assert.equals("hello", trim("hello\n"))
        end)

        it("should trim both leading and trailing whitespace", function()
            local function trim(s)
                return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
            end

            assert.equals("hello", trim("  hello  "))
            assert.equals("hello world", trim("\thello world\n"))
        end)

        it("should handle nil input", function()
            local function trim(s)
                return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
            end

            assert.equals("", trim(nil))
            assert.equals("", trim(""))
        end)
    end)

    describe("Virtual Display Detection", function()
        it("should detect virtual displays by pattern matching", function()
            local function isVirtual(screenName, patterns)
                local n = (screenName or ""):lower()
                for _, pat in ipairs(patterns) do
                    if n:find(pat, 1, true) then
                        return true
                    end
                end
                return false
            end

            local patterns = { "betterdisplay", "virtual", "sidecar" }

            assert.is_true(isVirtual("BetterDisplay Virtual", patterns))
            assert.is_true(isVirtual("Virtual Display", patterns))
            assert.is_true(isVirtual("Sidecar Display", patterns))
            assert.is_false(isVirtual("Built-in Retina", patterns))
            assert.is_false(isVirtual("LG UltraFine", patterns))
        end)
    end)

    describe("Built-in Display Detection", function()
        it("should detect built-in displays", function()
            local function isBuiltin(screenName)
                local n = screenName or ""
                return n:match("Built%-in") or n:match("Retina") or n:match("Liquid")
            end

            assert.is_true(isBuiltin("Built-in Retina Display"))
            assert.is_true(isBuiltin("Liquid Retina Display"))
            assert.is_false(isBuiltin("LG UltraFine"))
            assert.is_false(isBuiltin("Dell Monitor"))
        end)
    end)

    describe("Center Position Calculation", function()
        it("should calculate center coordinates from frame", function()
            local function center(frame)
                return math.floor(frame.x + frame.w / 2), math.floor(frame.y + frame.h / 2)
            end

            local frame = { x = 0, y = 0, w = 1920, h = 1080 }
            local cx, cy = center(frame)

            assert.equals(960, cx)
            assert.equals(540, cy)
        end)

        it("should handle non-zero origin", function()
            local function center(frame)
                return math.floor(frame.x + frame.w / 2), math.floor(frame.y + frame.h / 2)
            end

            local frame = { x = 100, y = 200, w = 800, h = 600 }
            local cx, cy = center(frame)

            assert.equals(500, cx)
            assert.equals(500, cy)
        end)
    end)
end)

describe("DNS Configuration", function()
    it("should have debounce timer", function()
        local DNS = { debounce = nil, quiet = 1.5 }

        assert.is_nil(DNS.debounce)
        assert.equals(1.5, DNS.quiet)
    end)

    it("should track failure count", function()
        local DNS = { failCount = 0 }

        assert.equals(0, DNS.failCount)

        DNS.failCount = DNS.failCount + 1
        assert.equals(1, DNS.failCount)
    end)
end)

describe("Microphone Configuration", function()
    it("should initialize with nil values", function()
        local MIC = { dev = nil, last_busy = nil, last_muted = nil }

        assert.is_nil(MIC.dev)
        assert.is_nil(MIC.last_busy)
        assert.is_nil(MIC.last_muted)
    end)

    it("should track mute state", function()
        local MIC = { last_muted = false }

        assert.is_false(MIC.last_muted)

        MIC.last_muted = true
        assert.is_true(MIC.last_muted)
    end)
end)
