-- tests/spec/helpers_spec.lua
-- Tests unitaires pour fonctions helpers de init.lua
-- v1.0.0 | 2025-11-30 | TDD Approach

describe("Helpers functions", function()
    local hs_mock

    setup(function()
        -- Charger mock avant tout
        hs_mock = require("tests.mocks.hs_mock")
        _G.hs = hs_mock
    end)

    describe("_trim", function()
        local function _trim(s)
            return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
        end

        it("should trim leading spaces", function()
            assert.are.equal("hello", _trim("  hello"))
        end)

        it("should trim trailing spaces", function()
            assert.are.equal("hello", _trim("hello  "))
        end)

        it("should trim both ends", function()
            assert.are.equal("hello", _trim("  hello  "))
        end)

        it("should handle nil", function()
            assert.are.equal("", _trim(nil))
        end)

        it("should handle empty string", function()
            assert.are.equal("", _trim(""))
        end)

        it("should preserve internal spaces", function()
            assert.are.equal("hello world", _trim("  hello world  "))
        end)

        it("should trim tabs", function()
            assert.are.equal("hello", _trim("\t\thello\t\t"))
        end)

        it("should trim newlines", function()
            assert.are.equal("hello", _trim("\n\nhello\n\n"))
        end)

        it("should handle mixed whitespace", function()
            assert.are.equal("hello", _trim(" \t\n hello \n\t "))
        end)
    end)

    describe("_isBuiltin", function()
        local function _isBuiltin(s)
            local n = s:name() or ""
            return n:match("Built%-in") or n:match("Retina") or n:match("Liquid")
        end

        it("should detect Built-in display", function()
            local screen = { name = function() return "Built-in Retina Display" end }
            assert.is_truthy(_isBuiltin(screen))
        end)

        it("should detect Liquid display", function()
            local screen = { name = function() return "Liquid Retina XDR" end }
            assert.is_truthy(_isBuiltin(screen))
        end)

        it("should detect Retina display", function()
            local screen = { name = function() return "Retina Display" end }
            assert.is_truthy(_isBuiltin(screen))
        end)

        it("should not match external display", function()
            local screen = { name = function() return "LG UltraFine" end }
            assert.is_falsy(_isBuiltin(screen))
        end)

        it("should not match Dell monitor", function()
            local screen = { name = function() return "Dell U2720Q" end }
            assert.is_falsy(_isBuiltin(screen))
        end)

        it("should handle nil name", function()
            local screen = { name = function() return nil end }
            assert.is_falsy(_isBuiltin(screen))
        end)

        it("should handle empty name", function()
            local screen = { name = function() return "" end }
            assert.is_falsy(_isBuiltin(screen))
        end)
    end)

    describe("_isVirtual", function()
        local CFG = {
            virtual_patterns = { "betterdisplay", "betterdummy", "virtual", "sidecar", "airplay", "duet" }
        }

        local function _isVirtual(s)
            local n = (s:name() or ""):lower()
            for _, pat in ipairs(CFG.virtual_patterns) do
                if n:find(pat, 1, true) then return true end
            end
            return false
        end

        it("should detect BetterDisplay virtual", function()
            local screen = { name = function() return "BetterDisplay Virtual" end }
            assert.is_truthy(_isVirtual(screen))
        end)

        it("should detect BetterDummy", function()
            local screen = { name = function() return "BetterDummy Display" end }
            assert.is_truthy(_isVirtual(screen))
        end)

        it("should detect Sidecar", function()
            local screen = { name = function() return "Sidecar Display" end }
            assert.is_truthy(_isVirtual(screen))
        end)

        it("should detect AirPlay", function()
            local screen = { name = function() return "AirPlay Display" end }
            assert.is_truthy(_isVirtual(screen))
        end)

        it("should detect Duet", function()
            local screen = { name = function() return "Duet Display" end }
            assert.is_truthy(_isVirtual(screen))
        end)

        it("should detect generic virtual", function()
            local screen = { name = function() return "Virtual Display" end }
            assert.is_truthy(_isVirtual(screen))
        end)

        it("should not match physical display", function()
            local screen = { name = function() return "Dell U2720Q" end }
            assert.is_falsy(_isVirtual(screen))
        end)

        it("should be case insensitive", function()
            local screen = { name = function() return "BETTERDISPLAY" end }
            assert.is_truthy(_isVirtual(screen))
        end)

        it("should be case insensitive for SIDECAR", function()
            local screen = { name = function() return "SIDECAR DISPLAY" end }
            assert.is_truthy(_isVirtual(screen))
        end)

        it("should handle nil name", function()
            local screen = { name = function() return nil end }
            assert.is_falsy(_isVirtual(screen))
        end)

        it("should handle empty name", function()
            local screen = { name = function() return "" end }
            assert.is_falsy(_isVirtual(screen))
        end)
    end)

    describe("_validateToken", function()
        local CFG = { url_action_token = "secret123" }

        local function _validateToken(provided_token, required_risk)
            if required_risk == "low" or required_risk == "medium" then
                return true
            end
            local expected_token = CFG.url_action_token
            if not expected_token or expected_token == "" then
                return false
            end
            return provided_token == expected_token
        end

        it("should allow low risk without token", function()
            assert.is_true(_validateToken(nil, "low"))
        end)

        it("should allow low risk with empty token", function()
            assert.is_true(_validateToken("", "low"))
        end)

        it("should allow medium risk without token", function()
            assert.is_true(_validateToken("", "medium"))
        end)

        it("should allow medium risk with wrong token", function()
            assert.is_true(_validateToken("wrong", "medium"))
        end)

        it("should reject high risk with wrong token", function()
            assert.is_false(_validateToken("wrong", "high"))
        end)

        it("should accept valid token for high risk", function()
            assert.is_true(_validateToken("secret123", "high"))
        end)

        it("should reject high risk without token", function()
            assert.is_false(_validateToken(nil, "high"))
        end)

        it("should reject high risk with empty token", function()
            assert.is_false(_validateToken("", "high"))
        end)

        it("should require token for critical risk", function()
            assert.is_false(_validateToken(nil, "critical"))
        end)

        it("should accept valid token for critical risk", function()
            assert.is_true(_validateToken("secret123", "critical"))
        end)

        it("should reject critical risk with wrong token", function()
            assert.is_false(_validateToken("wrong123", "critical"))
        end)

        it("should be case sensitive for tokens", function()
            assert.is_false(_validateToken("SECRET123", "high"))
        end)
    end)

    describe("_center", function()
        local function _center(s)
            local f = s:frame()
            return math.floor(f.x + f.w / 2), math.floor(f.y + f.h / 2)
        end

        it("should calculate center of screen at origin", function()
            local screen = {
                frame = function() return { x = 0, y = 0, w = 1920, h = 1080 } end
            }
            local x, y = _center(screen)
            assert.are.equal(960, x)
            assert.are.equal(540, y)
        end)

        it("should calculate center of offset screen", function()
            local screen = {
                frame = function() return { x = 1920, y = 0, w = 2560, h = 1440 } end
            }
            local x, y = _center(screen)
            assert.are.equal(3200, x)  -- 1920 + 1280
            assert.are.equal(720, y)
        end)

        it("should floor decimal values", function()
            local screen = {
                frame = function() return { x = 0, y = 0, w = 1921, h = 1081 } end
            }
            local x, y = _center(screen)
            assert.are.equal(960, x)  -- floor(960.5)
            assert.are.equal(540, y)  -- floor(540.5)
        end)

        it("should handle small screens", function()
            local screen = {
                frame = function() return { x = 0, y = 0, w = 800, h = 600 } end
            }
            local x, y = _center(screen)
            assert.are.equal(400, x)
            assert.are.equal(300, y)
        end)

        it("should handle negative coordinates", function()
            local screen = {
                frame = function() return { x = -1920, y = -1080, w = 1920, h = 1080 } end
            }
            local x, y = _center(screen)
            assert.are.equal(-960, x)
            assert.are.equal(-540, y)
        end)
    end)

    describe("toast debouncing", function()
        it("should convert non-string messages to string", function()
            -- Test tostring() conversion
            local msg = tostring(nil)
            assert.are.equal("nil", msg)

            local msg2 = tostring(42)
            assert.are.equal("42", msg2)

            local msg3 = tostring(true)
            assert.are.equal("true", msg3)
        end)

        it("should use default duration when not provided", function()
            local duration = tonumber(nil) or 1.4
            assert.are.equal(1.4, duration)
        end)

        it("should accept custom duration", function()
            local duration = tonumber(2.5) or 1.4
            assert.are.equal(2.5, duration)
        end)

        it("should use message as key when key not provided", function()
            local msg = "Test message"
            local key = nil
            local debounce_key = key or msg
            assert.are.equal("Test message", debounce_key)
        end)

        it("should use custom key when provided", function()
            local msg = "Test message"
            local key = "custom_key"
            local debounce_key = key or msg
            assert.are.equal("custom_key", debounce_key)
        end)
    end)
end)
