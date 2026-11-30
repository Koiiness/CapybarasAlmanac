-- Added to the last "Forever Companion" download so guildmates on the old
-- installer learn about the new name. Shows once per login until they switch.
local URL = "https://github.com/Koiiness/CapybarasAlmanac/releases/latest/download/Capybaras-Almanac-Windows-Installer.zip"
StaticPopupDialogs["FOREVERCOMPANION_RENAMED"] = {
    text = "Forever Companion is now |cffffd100Capybaras' Almanac|r.\n\nYour updater can't find new versions any more. "
        .. "Download the new Windows installer (link below; Ctrl+C to copy), run |cffffd100Update Capybaras Almanac.bat|r, "
        .. "and your settings and data come along. Then restart the game.",
    button1 = OKAY,
    hasEditBox = 1, editBoxWidth = 380,
    OnShow = function(self)
        local eb = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if eb then eb:SetText(URL) eb:HighlightText() eb:SetFocus() end
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    C_Timer.After(5, function() StaticPopup_Show("FOREVERCOMPANION_RENAMED") end)
    print("|cff7fd4ffForever Companion|r is now |cffffd100Capybaras' Almanac|r. Get the new installer: " .. URL)
end)
