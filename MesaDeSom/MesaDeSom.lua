local _, ns = ...

local PREFIX = "MesaDeSom"
local CUSTOM_DIR = "Interface\\AddOns\\MesaDeSom\\sounds\\"
local COOLDOWN = 2
local COLS, BTN_W, BTN_H, GAP = 3, 130, 26, 4
local MINIMAP_RADIUS = 80

local lastFrom = {}
local board, editor

local function IsCustomFile(spec)
    return spec:match("^[%w _%-]+%.[Mm][Pp]3$") or spec:match("^[%w _%-]+%.[Oo][Gg][Gg]$")
end

function ns.IsValidSpec(spec)
    return type(spec) == "string" and #spec <= 200 and (spec:match("^%d+$") or IsCustomFile(spec)) and true or false
end

function ns.Play(spec)
    if not ns.IsValidSpec(spec) then return end
    local _, handle = PlaySoundFile(tonumber(spec) or CUSTOM_DIR .. spec, "Master")
    return handle
end

local function Channel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

function ns.Trigger(spec)
    ns.Play(spec)
    local channel = Channel()
    if channel then C_ChatInfo.SendAddonMessage(PREFIX, spec, channel) end
end

function ns.Window(name, width, height, title)
    local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(width, height)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("TOP", 0, -5)
    t:SetText(title)
    tinsert(UISpecialFrames, name)
    f:Hide()
    return f
end

function ns.Button(parent, text, width, height)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, height or 22)
    b:SetText(text)
    return b
end

function ns.EditBox(parent, width)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width, 20)
    e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    return e
end

function ns.Label(parent, text, font)
    local l = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    l:SetText(text)
    return l
end

function ns.AddSound(name, spec)
    name = strtrim(name or "")
    if name == "" or not ns.IsValidSpec(spec) then return false end
    tinsert(MesaDeSomDB.sounds, { name = name, file = spec })
    ns.RefreshBoard()
    return true
end

local function OpenEditor(index)
    if not editor then
        editor = ns.Window("MesaDeSomEditor", 260, 110, "Editar botão")
        editor.name = ns.EditBox(editor, 220)
        editor.name:SetPoint("TOP", 0, -38)
        editor.save = ns.Button(editor, "Salvar", 74)
        editor.save:SetPoint("BOTTOMLEFT", 12, 12)
        editor.save:SetScript("OnClick", function()
            local text = strtrim(editor.name:GetText())
            if text ~= "" then MesaDeSomDB.sounds[editor.index].name = text end
            editor:Hide()
            ns.RefreshBoard()
        end)
        editor.name:SetScript("OnEnterPressed", function() editor.save:Click() end)
        editor.remove = ns.Button(editor, "Remover", 74)
        editor.remove:SetPoint("BOTTOM", 0, 12)
        editor.remove:SetScript("OnClick", function()
            tremove(MesaDeSomDB.sounds, editor.index)
            editor:Hide()
            ns.RefreshBoard()
        end)
        editor.cancel = ns.Button(editor, "Cancelar", 74)
        editor.cancel:SetPoint("BOTTOMRIGHT", -12, 12)
        editor.cancel:SetScript("OnClick", function() editor:Hide() end)
    end
    editor.index = index
    editor.name:SetText(MesaDeSomDB.sounds[index].name)
    editor:Show()
    editor.name:SetFocus()
end

local function BoardButtonClick(self, button)
    if button == "RightButton" then
        OpenEditor(self.index)
    else
        ns.Trigger(MesaDeSomDB.sounds[self.index].file)
    end
end

local function BoardButtonEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(MesaDeSomDB.sounds[self.index].name)
    GameTooltip:AddLine("Clique: tocar para a party", 1, 1, 1)
    GameTooltip:AddLine("Botão direito: renomear ou remover", 1, 1, 1)
    GameTooltip:Show()
end

local function BuildBoard()
    board = ns.Window("MesaDeSomBoard", COLS * (BTN_W + GAP) + 20, 120, "Mesa de Som")
    board.buttons = {}
    board.empty = ns.Label(board, "Nenhum som ainda. Clique em \"Adicionar sons\".", "GameFontDisable")
    board.empty:SetPoint("TOP", 0, -40)
    local add = ns.Button(board, "Adicionar sons", 120)
    add:SetPoint("BOTTOMLEFT", 12, 10)
    add:SetScript("OnClick", function() ns.ToggleBrowser() end)
    board.mute = CreateFrame("CheckButton", nil, board, "UICheckButtonTemplate")
    board.mute:SetSize(24, 24)
    board.mute:SetPoint("BOTTOMRIGHT", -110, 9)
    board.mute:SetScript("OnClick", function(self) MesaDeSomDB.mute = self:GetChecked() and true or false end)
    ns.Label(board.mute, "Mutar a party", "GameFontNormalSmall"):SetPoint("LEFT", board.mute, "RIGHT", 2, 0)
end

function ns.RefreshBoard()
    if not board then return end
    local sounds = MesaDeSomDB.sounds
    for i, s in ipairs(sounds) do
        local b = board.buttons[i]
        if not b then
            b = ns.Button(board, "", BTN_W, BTN_H)
            b:SetPoint("TOPLEFT", 12 + ((i - 1) % COLS) * (BTN_W + GAP), -30 - math.floor((i - 1) / COLS) * (BTN_H + GAP))
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            b:SetScript("OnClick", BoardButtonClick)
            b:SetScript("OnEnter", BoardButtonEnter)
            b:SetScript("OnLeave", GameTooltip_Hide)
            board.buttons[i] = b
        end
        b.index = i
        b:SetText(s.name)
        b:Show()
    end
    for i = #sounds + 1, #board.buttons do board.buttons[i]:Hide() end
    board.empty:SetShown(#sounds == 0)
    board.mute:SetChecked(MesaDeSomDB.mute)
    board:SetHeight(76 + math.max(1, math.ceil(#sounds / COLS)) * (BTN_H + GAP))
end

function ns.ToggleBoard()
    if not board then BuildBoard() end
    ns.RefreshBoard()
    board:SetShown(not board:IsShown())
end

local function CreateMinimapButton()
    local b = CreateFrame("Button", "MesaDeSomMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Drum_01")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    local function Place()
        local a = math.rad(MesaDeSomDB.minimapAngle)
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * MINIMAP_RADIUS, math.sin(a) * MINIMAP_RADIUS)
    end

    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            MesaDeSomDB.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            Place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", ns.ToggleBoard)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Mesa de Som")
        GameTooltip:AddLine("Clique: abrir a mesa", 1, 1, 1)
        GameTooltip:AddLine("Arrastar: mover o botão", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    Place()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("CHAT_MSG_ADDON")
events:SetScript("OnEvent", function(self, event, arg1, msg, _, sender)
    if event == "ADDON_LOADED" then
        if arg1 ~= "MesaDeSom" then return end
        MesaDeSomDB = MesaDeSomDB or {}
        MesaDeSomDB.sounds = MesaDeSomDB.sounds or { { name = "Numa boa", file = "558140" } }
        MesaDeSomDB.minimapAngle = MesaDeSomDB.minimapAngle or 200
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        CreateMinimapButton()
        self:UnregisterEvent("ADDON_LOADED")
    elseif arg1 == PREFIX and not MesaDeSomDB.mute then
        if Ambiguate(sender, "none") == UnitName("player") then return end
        local now = GetTime()
        if now - (lastFrom[sender] or 0) < COOLDOWN then return end
        lastFrom[sender] = now
        ns.Play(msg)
    end
end)

SLASH_MESADESOM1 = "/mesa"
SlashCmdList.MESADESOM = function() ns.ToggleBoard() end
