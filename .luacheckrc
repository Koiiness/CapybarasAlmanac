-- luacheck settings for Capybaras' Almanac (run: luacheck CapybarasAlmanac).
-- WoW runs Lua 5.1. luacheck still accepts Lua 5.2+ syntax such as goto or
-- //, so CI also compiles every file with Lua 5.1 (tests/check_files.py).
std = "lua51"
max_line_length = false

-- Style only: unused arguments and loop variables, shadowing, empty
-- branches, "not (a < b)". Kept off so the check stays about real mistakes:
-- unknown globals (typos), writing globals, values never set, and unused
-- code (variables, functions and values never read: 211, 231, 311 are on).
ignore = {
    "212", "213", "411", "421", "431", "542", "581", "582",
}

-- What the addon defines for WoW (saved data, slash commands, key bindings,
-- the addon compartment) and the WoW tables it adds entries to.
globals = {
    "CapybarasAlmanacDB",
    "SLASH_CAPYBARASALMANAC1", "SLASH_CAPYBARASALMANAC2", "SlashCmdList",
    "BINDING_HEADER_CAPYBARASALMANAC", "BINDING_NAME_CAPYBARASALMANAC_TOGGLE", "CapybarasAlmanac_Toggle",
    "CapybarasAlmanac_OnAddonCompartmentClick", "CapybarasAlmanac_OnAddonCompartmentEnter",
    "CapybarasAlmanac_OnAddonCompartmentLeave",
    "StaticPopupDialogs", "UISpecialFrames",
}

-- The WoW API, frames and constants the addon reads, and other addons'
-- APIs (Auctionator, TSM, LibStub). A new one goes here; a name luacheck
-- doesn't know is usually a typo.
read_globals = {
    -- Bags, Make room: free slots, and picking an item up to destroy.
    "GetContainerNumFreeSlots", "ClearCursor", "PickupContainerItem", "CursorHasItem",
    -- Key Bindings (Settings, Look and alerts: the window's keyboard shortcut).
    "GetBindingKey", "Settings", "KeyBindingFrame", "KeyBindingFrame_LoadUI",
    "AuctionHouseFrame", "Auctionator", "BANK_CONTAINER", "BOOKTYPE_SPELL", "CANCEL", "C_AddOns",
    "C_AuctionHouse", "C_ChatInfo", "C_ClassColor", "C_ClassTalents", "C_Container",
    "C_CurrencyInfo", "C_EncounterJournal", "C_Item", "C_Map", "C_MerchantFrame", "C_QuestLog",
    "C_SpecializationInfo", "C_Spell", "C_SpellBook", "C_SuperTrack", "C_Texture", "C_Timer",
    "C_TooltipInfo", "C_TradeSkillUI", "C_Traits", "CanDualWield", "CanMerchantRepair",
    "CharacterFrame", "CreateColor", "CreateFont", "CreateFrame", "CreateVector2D",
    "EJ_GetEncounterInfo", "EJ_GetInstanceByIndex", "EJ_GetNumLoot", "EJ_GetNumTiers",
    "EJ_SelectInstance", "EJ_SelectTier", "EJ_SetLootFilter", "EncounterJournal", "Enum",
    "EquipItemByName", "GameFontHighlight", "GameFontHighlightSmall", "GameFontNormal",
    "GameFontNormalLarge", "GameFontNormalSmall", "GameTooltip",
    "GameTooltip_AnchorComparisonTooltips", "GameTooltip_Hide", "GameTooltip_ShowCompareItem",
    "GetAddOnMetadata", "GetAuctionItemInfo", "GetBuildInfo", "GetContainerItemInfo",
    "GetContainerItemLink", "GetContainerNumSlots", "GetCraftDisplaySkillLine", "GetCraftInfo",
    "GetCraftNumReagents", "GetCraftReagentInfo", "GetCraftReagentItemLink", "GetCursorPosition",
    "GetDetailedItemLevelInfo", "GetFileIDFromPath", "GetInstanceInfo",
    "GetInventoryItemDurability", "GetInventoryItemLink", "GetItemCount", "GetItemIcon",
    "GetItemInfo", "GetItemInfoInstant", "GetItemQualityColor", "GetItemStats",
    "GetItemSubClassInfo", "GetLFDChoiceOrder", "GetLFGDungeonInfo", "GetLootSlotInfo",
    "GetLootSlotLink", "GetLootSourceInfo", "GetMaxPlayerLevel", "GetMerchantItemInfo", "GetNumTalentGroups", "GetNumSpecGroups", "GetMerchantItemCostInfo", "GetMerchantItemCostItem",
    "GetMerchantItemLink", "GetMerchantNumItems", "GetMoney", "GetNormalizedRealmName",
    "GetNumAuctionItems", "GetNumCrafts", "GetNumLootItems", "GetNumQuestLogChoices",
    "GetNumQuestLogEntries", "GetNumQuestLogRewards", "GetNumSkillLines", "GetNumSpellTabs",
    "GetNumTalentTabs", "GetNumTalents", "GetNumTradeSkills", "GetNumTrainerServices",
    "GetProfessionInfo", "GetProfessions", "GetQuestGreenRange", "GetQuestLogItemLink",
    "GetQuestLogRewardXP", "GetQuestLogSelection", "GetQuestLogTitle", "GetQuestTagInfo",
    "GetRealZoneText", "GetRealmName", "GetRepairAllCost", "GetSkillLineInfo", "GetSpecialization",
    "GetSpecializationInfo", "GetSpellBookItemInfo", "GetSpellBookItemName", "GetSpellInfo",
    "GetSpellName", "GetSpellTabInfo", "GetTalentInfo", "GetTalentTabInfo", "GetTime",
    "GetTradeSkillInfo", "GetTradeSkillItemLink", "GetTradeSkillLine", "GetTradeSkillNumReagents",
    "GetTradeSkillReagentInfo", "GetTradeSkillReagentItemLink", "GetTradeSkillSelectionIndex",
    "GetTrainerServiceCost", "GetTrainerServiceInfo", "GetTrainerServiceLevelReq",
    "GetTrainerServiceSkillReq", "GetTrainerServiceTypeFilter", "GetUIPanel", "GetUnitName",
    "GetUnspentTalentPoints", "GetXPExhaustion", "GetZoneText", "GetSubZoneText", "GetQuestID", "IsIndoors", "LOOT_ITEM_SELF", "ITEM_MIN_SKILL", "GetTaxiMapID", "MerchantFrame", "NumTaxiNodes", "TaxiNodeGetType", "TaxiNodePosition", "TaxiNodeName", "C_TaxiMap", "HandleModifiedItemClick",
    "ITEM_UNIQUE", "InCombatLockdown", "IsAddOnLoaded", "IsInGuild", "IsInInstance", "IsMacClient",
    "IsModifiedClick", "IsMouseButtonDown", "IsPlayerSpell", "IsShiftKeyDown", "IsSpellKnown",
    "IsTradeskillTrainer", "ItemRefTooltip", "LOCALIZED_CLASS_NAMES_MALE", "LibStub", "LoadAddOn",
    "MainMenuBar", "Minimap", "NO", "NUM_BAG_SLOTS", "NUM_BANKBAGSLOTS", "NUM_BANKGENERIC_SLOTS", "NUM_CONTAINER_FRAMES",
    "NUM_TOTAL_EQUIPPED_BAG_SLOTS", "NineSliceUtil", "OKAY", "OpenWorldMap",
    "PLAYER_FACTION_COLORS", "PanelTemplates_DeselectTab", "PanelTemplates_SelectTab",
    "PanelTemplates_TabResize", "PlaySound", "ProfessionsFrame", "RAID_CLASS_COLORS",
    "RETRIEVING_ITEM_INFO", "SOUNDKIT", "Screenshot", "SelectQuestLogEntry", "SetPortraitTexture",
    "SetTrainerServiceTypeFilter", "ShowUIPanel", "StaticPopup_Show", "TSM_API",
    "TooltipComparisonManager", "TooltipDataProcessor", "TradeSkillFrame", "UIParent", "UiMapPoint",
    "UnitAffectingCombat", "UnitCharacterPoints", "UnitClass", "UnitExists", "UnitFactionGroup",
    "UnitGUID", "UnitIsDead", "UnitLevel", "UnitName", "UnitRace", "UnitXP", "UnitXPMax",
    "UseContainerItem", "WorldFrame", "WorldMapFrame", "YES", "bit", "canaccessvalue", "date",
    "debugprofilestop", "debugstack", "geterrorhandler", "hooksecurefunc", "issecretvalue",
    "seterrorhandler", "strjoin", "strtrim", "time", "tinsert", "tostringall", "wipe",
}
