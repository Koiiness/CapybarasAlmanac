local LOCS = { [0] = "INVTYPE_WEAPON", "INVTYPE_CHEST", "INVTYPE_HEAD", "", "INVTYPE_FINGER", "", "" }
local function info(id)
  local n = tonumber(tostring(id):match("item:(%d+)")) or tonumber(id)
  if not n then return end
  local loc = LOCS[n % 7]
  local cls = (loc == "INVTYPE_WEAPON") and 2 or (loc ~= "" and 4 or 7)
  return n, loc, cls
end
GetItemInfo = function(id) local n, loc, cls = info(id) if not n then return end
  return "Item"..n, "|cff1eff00|Hitem:"..n..":::::::::::::|h[Item"..n.."]|h|r", 2, 10 + n % 50, n % 40, "x", "y", 1, loc, 134400, 100 + n % 900, cls, 1, 2 end
GetItemInfoInstant = function(id) local n, loc, cls = info(id) if not n then return end return n, "x", "y", loc, 134400, cls, 1 end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
C_Item.GetItemInfoInstant = GetItemInfoInstant
C_Item.GetItemCount = function() return 0 end
C_Item.GetItemStats = function(link) local n = tonumber(link:match("item:(%d+)")) or 1 return { ITEM_MOD_INTELLECT_SHORT = n % 9, ITEM_MOD_STAMINA_SHORT = n % 7, RESISTANCE0_NAME = n % 30 } end
C_Item.RequestLoadItemDataByID = function() _TEST.requests = (_TEST.requests or 0) + 1 end
C_Container = C_Container or {}
local bag = {}
for s = 1, 16 do local id = 2589 + s * 3 bag[s] = { itemID = id, stackCount = 1, hyperlink = "|cffffffff|Hitem:"..id..":::::::::::::|h[x]|h|r", quality = 2 } end
C_Container.GetContainerNumSlots = function(b) if b >= 0 and b <= 4 then return 16 end return 0 end
C_Container.GetContainerItemInfo = function(b, s) if b == 0 then return bag[s] end end
C_Container.GetContainerItemLink = function(b, s) if b == 0 and bag[s] then return bag[s].hyperlink end end
for s = 1, 18 do _TEST.gear[s] = "|cffffffff|Hitem:"..(3000+s*7)..":::::::::::::|h[g]|h|r" end
UnitGUID = function() return "Player-9999-00000001" end
IsInInstance = function() return false end
UnitExists = function() return false end
GetNumLootItems = function() return 0 end
C_TooltipInfo = { GetHyperlink = function(link) return { lines = { { leftText = "Item" }, { leftText = "Binds when equipped" }, { leftText = "+5 Intellect" } } } end }
GetInstanceInfo = function() return "Elwynn", "none" end
GetTalentTabInfo = nil
