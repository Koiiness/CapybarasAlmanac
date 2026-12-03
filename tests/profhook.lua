P = { calls = {}, total = 0 }
local getinfo = debug.getinfo
function P.hook()
  local i = getinfo(2, "S")
  local src = i.source
  if src:sub(1,1) == "@" and not src:find("stubs") then
    local k = src:sub(2) .. ":" .. i.linedefined
    P.calls[k] = (P.calls[k] or 0) + 1
    P.total = P.total + 1
  end
end
function P.start() P.calls = {} P.total = 0 P.t0 = os.clock() debug.sethook(P.hook, "c") end
function P.stop()
  debug.sethook()
  P.ms = (os.clock() - P.t0) * 1000
  local byFile, list = {}, {}
  for k, n in pairs(P.calls) do
    local f = k:match("^(.-):")
    byFile[f] = (byFile[f] or 0) + n
    list[#list+1] = { k = k, n = n }
  end
  table.sort(list, function(a,b) return a.n > b.n end)
  local fl = {}
  for f, n in pairs(byFile) do fl[#fl+1] = { k = f, n = n } end
  table.sort(fl, function(a,b) return a.n > b.n end)
  local out = {}
  out[#out+1] = string.format("  calls=%d  cpu=%.1f ms  timersPending=%d", P.total, P.ms, #_TEST.timers)
  local s = {} for i = 1, math.min(8, #fl) do s[#s+1] = fl[i].k .. "=" .. fl[i].n end
  out[#out+1] = "  by file: " .. table.concat(s, ", ")
  local s2 = {} for i = 1, math.min(10, #list) do s2[#s2+1] = list[i].k .. " x" .. list[i].n end
  out[#out+1] = "  top fns: " .. table.concat(s2, ", ")
  return table.concat(out, "\n")
end
