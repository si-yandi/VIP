if not game:IsLoaded() then
    game.Loaded:Wait()
end

local VD_URL = "https://api.polsec.net/loader/cc3efb83d15d1736/8957e6933445bb2f"
local TDX_URL = "https://api.polsec.net/loader/cc3efb83d15d1736/c504d2a2559fe671"
local KL_URL = "https://api.polsec.net/loader/cc3efb83d15d1736/c60703c568d9a1a5"
local MM2_URL = "https://api.polsec.net/loader/cc3efb83d15d1736/8c50e8ee570d56f9"
local NS_URL = "https://api.polsec.net/loader/cc3efb83d15d1736/c45e8a5dfd31b4ad"
local GW_URL = "https://api.polsec.net/loader/cc3efb83d15d1736/cd6266090c202a5d"

local ROUTES = {
    [6739698191] = { "Violence District", VD_URL },
    [93978595733734] = { "Violence District", VD_URL },
    [9245727061] = { "Violence District", VD_URL },

    [3541611379] = { "TowerDefenseX", TDX_URL },
    [9503261072] = { "TowerDefenseX", TDX_URL },
    [11739766412] = { "TowerDefenseX", TDX_URL },

    [1451439645] = { "King Legacy", KL_URL },
    [4520749081] = { "King Legacy", KL_URL },
    [6381829480] = { "King Legacy", KL_URL },
    [15759515082] = { "King Legacy", KL_URL },

    [66654135] = { "Murder Mystery 2", MM2_URL },
    [142823291] = { "Murder Mystery 2", MM2_URL },

    [10775400864] = { "Native Southerner", NS_URL },
    [129481103505596] = { "Native Southerner", NS_URL },

    [9926275858] = { "Grimwilds", GW_URL },
    [131265944306448] = { "Grimwilds", GW_URL },
    [80862109700822] = { "Grimwilds", GW_URL },
}

local function log(message)
    print("[Nexara] " .. tostring(message))
end

local function getEnvironment()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    return _G
end

local route = ROUTES[game.PlaceId] or ROUTES[game.GameId]
if not route then
    log("Unsupported game.")
    return
end

local env = getEnvironment()

env.NexaraLoaderState = env.NexaraLoaderState or { loaded = {} }
local state = env.NexaraLoaderState
state.loaded = state.loaded or {}

local gameName = route[1]
local currentState = state.loaded[gameName]

if currentState == true then
    if gameName ~= "Violence District" or _G.Nexara_CurrentWindow ~= nil then
        log("Already loaded.")
        return
    end
end

if type(currentState) == "number" and os.clock() - currentState < 15 then
    log("Loader is already running.")
    return
end

state.loaded[gameName] = os.clock()

local synTbl = rawget(_G, "syn") or rawget(env, "syn")
local httpTbl = rawget(_G, "http") or rawget(env, "http")
local reqFn = (type(request) == "function" and request)
    or (type(http_request) == "function" and http_request)
    or (type(synTbl) == "table" and type(synTbl.request) == "function" and synTbl.request)
    or (type(httpTbl) == "table" and type(httpTbl.request) == "function" and httpTbl.request)

local function isValidLua(s)
    return type(s) == "string" and #s > 20 and not s:match("^%s*<")
end

if type(loadstring) ~= "function" then
    state.loaded[gameName] = nil
    log("Loadstring is unavailable.")
    return
end

local function tryCompile(body)
    if not isValidLua(body) then
        return nil, nil, nil
    end
    local tCmp = os.clock()
    local ok, fn, err = pcall(loadstring, body)
    local cmpSec = os.clock() - tCmp
    if ok and type(fn) == "function" then
        return fn, #body, cmpSec
    end
    return nil, nil, tostring(ok and err or fn)
end

local function fetchAndCompile(url)
    local lastErr = nil
    for attempt = 1, 3 do
        if reqFn then
            local opts = (attempt >= 2)
                and { Url = url, Method = "GET", Headers = { ["Accept-Encoding"] = "identity" } }
                or { Url = url, Method = "GET" }
            local ok2, res = pcall(reqFn, opts)
            local body = (ok2 and type(res) == "table") and (res.Body or res.body) or nil
            local fn, bytes, cmpOrErr = tryCompile(body)
            if fn then
                return fn, bytes, cmpOrErr
            elseif cmpOrErr then
                lastErr = cmpOrErr
            end
        end

        local ok, result = pcall(function()
            return game:HttpGet(url, true)
        end)
        if ok then
            local fn, bytes, cmpOrErr = tryCompile(result)
            if fn then
                return fn, bytes, cmpOrErr
            elseif cmpOrErr then
                lastErr = cmpOrErr
            end
        end

        if attempt < 3 then
            task.wait(0.4)
        end
    end
    return nil, nil, lastErr
end

log("Downloading " .. gameName .. "...")
local tDl = os.clock()
local compiled, srcBytes, cmpSecOrErr = fetchAndCompile(route[2])
if not compiled then
    state.loaded[gameName] = nil
    if cmpSecOrErr then
        log("Compilation failed: " .. tostring(cmpSecOrErr))
    else
        log("Download failed.")
    end
    return
end
local dlSec = math.max(0, (os.clock() - tDl) - (cmpSecOrErr or 0))
local srcKb = math.floor(((srcBytes or 0) / 1024) + 0.5)
local cmpSec = cmpSecOrErr or 0

log(string.format("Starting %s... (dl %.1fs / %dKB, cmp %.1fs)", gameName, dlSec, srcKb, cmpSec))
local runOK, runError = pcall(compiled)
compiled = nil

if not runOK then
    state.loaded[gameName] = nil
    log("Runtime error: " .. tostring(runError))
    return
end

if gameName == "Violence District" and _G.Nexara_CurrentWindow == nil then
    state.loaded[gameName] = nil
    log("UI was not detected.")
else
    state.loaded[gameName] = true
    log(gameName .. " loaded successfully.")
end
