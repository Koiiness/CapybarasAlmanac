# Boot with a pre-seeded saved table, working tickers, and the frames each
# file creates (to drive the research worker's OnUpdate).
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lupa import lua51
from load import ADDON, HERE, DEV_DEFAULT
toc = [l.strip() for l in open(ADDON + 'CapybarasAlmanac.toc') if l.strip().endswith('.lua')]

EXTRA = r'''
local T = _TEST
GetBuildInfo = function() return "1.15.8", "65000", "Nov 1 2026", T.build or 11508 end
-- Tickers that really tick (the plain stubs never run them).
C_Timer.NewTicker = function(d, fn)
    local t = { cancelled = false }
    t.Cancel = function() t.cancelled = true end
    local function tick()
        if t.cancelled then return end
        fn()
        if not t.cancelled then C_Timer.After(d, tick) end
    end
    C_Timer.After(d, tick)
    return t
end
-- Frames by the file that made them.
T.frames = {}
local plain = CreateFrame
CreateFrame = function(...)
    local f = plain(...)
    table.insert(T.frames, { file = _FILE, f = f })
    return f
end
function T.tickWorker(n)
    for _ = 1, n or 1 do
        for _, e in ipairs(T.frames) do
            if e.file == "Research.lua" and e.f.shown and e.f.scripts.OnUpdate then e.f.scripts.OnUpdate(e.f, 0.016) end
        end
    end
end
-- Time moves in small steps, so tickers scheduled along the way run too.
local jump = T.advance
function T.advance(dt)
    while dt > 0.05 do jump(0.05) dt = dt - 0.05 end
    jump(dt)
end
C_AddOns = C_AddOns or {}
T.versions = { QuestieDB = "1.1.6", AtlasLootClassic = "v1.5.0" }
C_AddOns.GetAddOnMetadata = function(addon, field) if field == "Version" then return T.versions[addon] end end
'''

def new_runtime(db=None, dev=None, setup=None):
    if dev is None: dev = DEV_DEFAULT   # (--nodev: as players get it, without Dev.lua)
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(HERE + 'stubs.lua').read())
    L.execute(EXTRA)
    G = L.globals()
    if setup: L.execute(setup)
    ns = L.table()
    load = L.eval('function(src, name, ns) _FILE = name local f, err = loadstring(src, "@" .. name) if not f then error(err) end return f("CapybarasAlmanac", ns) end')
    for f in toc:
        if f == 'Dev.lua' and not dev: continue
        load(open(ADDON + f).read(), f, ns)
    if db is not None:
        G.CapybarasAlmanacDB = db
    T = G._TEST
    return L, ns, T

def start(L, ns, T, advance=30):
    T.fire("ADDON_LOADED", "CapybarasAlmanac")
    T.fire("PLAYER_LOGIN")
    T.advance(advance)

# Copy a Lua table across runtimes (as a saved file would: plain data only).
def copy_into(L, t):
    ser = L.eval(r'''function(t)
      local function s(v)
        local ty = type(v)
        if ty == "table" then
          local parts = {}
          for k, x in pairs(v) do
            local kt = type(k)
            if (kt == "string" or kt == "number") and (type(x) ~= "function" and type(x) ~= "userdata") then
              parts[#parts+1] = "[" .. (kt == "string" and string.format("%q", k) or tostring(k)) .. "]=" .. s(x)
            end
          end
          return "{" .. table.concat(parts, ",") .. "}"
        elseif ty == "string" then return string.format("%q", v)
        elseif ty == "number" or ty == "boolean" then return tostring(v)
        else return "nil" end
      end
      return s(t)
    end''')
    return ser(t)
def load_into(L2, text):
    return L2.eval('function(s) return assert(loadstring("return " .. s))() end')(text)
