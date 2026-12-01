-- Adds "Reset for New Dungeon" to the Dungeon Finder eye menu, next to "Teleport to
-- Dungeon". The server does the work (its ".lfg refresh" command): the Dungeon Finder
-- party becomes a normal party again with the same players and bots, 5-man dungeon saves
-- are cleared (raid saves are not) and the random dungeon cooldown ends. The server also
-- checks that everyone is outside and that nobody is queued.

local ENTRY = "Reset for New Dungeon"
local COMMAND = ".lfg refresh"

local function warn(message)
    UIErrorsFrame:AddMessage(message, 1, .1, .1)
end

-- Why the reset cannot be used right now, or nil.
local function blocked()
    if IsInInstance() then return "Leave the dungeon first." end
end

StaticPopupDialogs["FTA_DUNGEON_RESET"] = {
    text = "Reset your Dungeon Finder group?\n\nYour party and bots stay together. Dungeon saves (not raids) are "
        .. "cleared, so you can queue for a new dungeon.",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        local reason = blocked()
        if reason then warn(reason) else SendChatMessage(COMMAND, "SAY") end
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

local function choose()
    local reason = blocked()
    if reason then warn(reason) else StaticPopup_Show("FTA_DUNGEON_RESET") end
end

-- Runs after the game has built its menu, and only adds a button below its entries.
local function addEntry(_, level)
    if (level or UIDROPDOWNMENU_MENU_LEVEL or 1) ~= 1 or not IsPartyLFG() then return end
    local info = UIDropDownMenu_CreateInfo()
    info.text = ENTRY
    info.func = choose
    UIDropDownMenu_AddButton(info)
end

-- The menu keeps its own reference to the game's function, so the hook goes there. A
-- secure hook leaves the game's entries, such as the teleports, as the game made them.
if MiniMapLFGFrameDropDown and MiniMapLFGFrameDropDown.initialize then
    hooksecurefunc(MiniMapLFGFrameDropDown, "initialize", addEntry)
end
