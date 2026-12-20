local _, ns = ...

local ROWS, ROW_H = 16, 18
local MAX_RESULTS = 5000
local DATA_ADDON = "MesaDeSom_Sounds"

local browser
local results = {}
local offset, selected, previewHandle = 0, nil, nil
local searchToken = 0

local function LoadData()
    if not MesaDeSomSoundData then
        local load = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
        load(DATA_ADDON)
    end
    return MesaDeSomSoundData
end

local function ResultCount()
    return #results / 2
end

local function Entry(n)
    local t = MesaDeSomSoundData[results[n * 2 - 1]]
    local i = results[n * 2]
    return t[1], t[i], t[i + 1]
end

local function StopPreview()
    if previewHandle then
        StopSound(previewHandle)
        previewHandle = nil
    end
end

local function Refresh()
    local count = ResultCount()
    offset = math.max(0, math.min(offset, count - ROWS))
    for r = 1, ROWS do
        local row, n = browser.rows[r], offset + r
        if n <= count then
            local dir, name = Entry(n)
            row.n = n
            row.text:SetText(name .. "  |cff808080" .. dir .. "|r")
            row.selected:SetShown(n == selected)
            row:Show()
        else
            row:Hide()
        end
    end
    if not MesaDeSomSoundData then
        browser.status:SetText("Ative o addon \"Mesa de Som - Sons\" na lista de addons.")
    elseif count == 0 then
        browser.status:SetText("Digite pelo menos 2 letras. Ex.: peon, troll yes, murloc")
    else
        browser.status:SetText(string.format("%d-%d de %d%s", offset + 1, math.min(offset + ROWS, count), count,
            count >= MAX_RESULTS and "+" or ""))
    end
end

local function Search(text)
    wipe(results)
    offset, selected = 0, nil
    browser.add:Disable()
    local data = LoadData()
    local words = {}
    for w in strtrim(text):lower():gmatch("%S+") do words[#words + 1] = w end
    if data and #table.concat(words) >= 2 then
        for d = 1, #data do
            local t = data[d]
            local dir = t[1]
            for i = 2, #t, 2 do
                local name, ok = t[i], true
                for _, w in ipairs(words) do
                    if not (name:find(w, 1, true) or dir:find(w, 1, true)) then
                        ok = false
                        break
                    end
                end
                if ok then
                    results[#results + 1] = d
                    results[#results + 1] = i
                    if ResultCount() >= MAX_RESULTS then break end
                end
            end
            if ResultCount() >= MAX_RESULTS then break end
        end
    end
    Refresh()
end

local function SelectRow(row)
    selected = row.n
    local _, name, fid = Entry(selected)
    browser.name:SetText((name:gsub("%.%w+$", "")))
    browser.add:Enable()
    StopPreview()
    previewHandle = ns.Play(tostring(fid))
    Refresh()
end

local function Build()
    browser = ns.Window("MesaDeSomBrowser", 560, 500, "Adicionar sons")

    ns.Label(browser, "Buscar:"):SetPoint("TOPLEFT", 16, -36)
    browser.search = ns.EditBox(browser, 450)
    browser.search:SetPoint("TOPLEFT", 80, -32)
    browser.search:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        searchToken = searchToken + 1
        local token = searchToken
        C_Timer.After(0.35, function()
            if token == searchToken then Search(self:GetText()) end
        end)
    end)
    browser.search:SetScript("OnEnterPressed", function(self)
        searchToken = searchToken + 1
        Search(self:GetText())
        self:ClearFocus()
    end)

    local list = CreateFrame("Frame", nil, browser)
    list:SetPoint("TOPLEFT", 12, -60)
    list:SetSize(536, ROWS * ROW_H)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta * 3
        Refresh()
    end)

    browser.rows = {}
    for r = 1, ROWS do
        local row = CreateFrame("Button", nil, list)
        row:SetSize(536, ROW_H)
        row:SetPoint("TOPLEFT", 0, -(r - 1) * ROW_H)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.selected = row:CreateTexture(nil, "BACKGROUND")
        row.selected:SetAllPoints()
        row.selected:SetColorTexture(1, 0.82, 0, 0.25)
        row.text = ns.Label(row, "", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", 4, 0)
        row.text:SetPoint("RIGHT", -4, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)
        row:SetScript("OnClick", SelectRow)
        browser.rows[r] = row
    end

    browser.status = ns.Label(browser, "", "GameFontNormalSmall")
    browser.status:SetPoint("TOPLEFT", 16, -64 - ROWS * ROW_H)

    local up = ns.Button(browser, "<", 28)
    up:SetPoint("TOPRIGHT", -46, -60 - ROWS * ROW_H)
    up:SetScript("OnClick", function() offset = offset - ROWS Refresh() end)
    local down = ns.Button(browser, ">", 28)
    down:SetPoint("LEFT", up, "RIGHT", 2, 0)
    down:SetScript("OnClick", function() offset = offset + ROWS Refresh() end)

    local y = -90 - ROWS * ROW_H
    ns.Label(browser, "Nome:"):SetPoint("TOPLEFT", 16, y - 4)
    browser.name = ns.EditBox(browser, 220)
    browser.name:SetPoint("TOPLEFT", 80, y)
    browser.add = ns.Button(browser, "Adicionar à mesa", 130)
    browser.add:SetPoint("LEFT", browser.name, "RIGHT", 8, 0)
    browser.add:Disable()
    browser.add:SetScript("OnClick", function()
        local _, _, fid = Entry(selected)
        if ns.AddSound(browser.name:GetText(), tostring(fid)) then
            UIErrorsFrame:AddMessage("Adicionado: " .. strtrim(browser.name:GetText()), 0.2, 1, 0.2)
        end
    end)
    local stop = ns.Button(browser, "Parar", 70)
    stop:SetPoint("LEFT", browser.add, "RIGHT", 4, 0)
    stop:SetScript("OnClick", StopPreview)

    y = y - 36
    local hint = ns.Label(browser, "Som próprio: coloque o .mp3/.ogg em Interface\\AddOns\\MesaDeSom\\sounds e reinicie o jogo.", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 16, y)
    hint:SetWidth(528)
    hint:SetJustifyH("LEFT")
    y = y - 18
    ns.Label(browser, "Arquivo:"):SetPoint("TOPLEFT", 16, y - 4)
    local file = ns.EditBox(browser, 220)
    file:SetPoint("TOPLEFT", 80, y)
    local addFile = ns.Button(browser, "Adicionar arquivo", 130)
    addFile:SetPoint("LEFT", file, "RIGHT", 8, 0)
    addFile:SetScript("OnClick", function()
        local spec = strtrim(file:GetText())
        if ns.AddSound((spec:gsub("%.%w+$", "")), spec) then
            UIErrorsFrame:AddMessage("Adicionado: " .. spec, 0.2, 1, 0.2)
            file:SetText("")
        else
            UIErrorsFrame:AddMessage("Nome inválido. Use só letras, números, espaço, - e _, terminando em .mp3 ou .ogg", 1, 0.2, 0.2)
        end
    end)
    local testFile = ns.Button(browser, "Ouvir", 70)
    testFile:SetPoint("LEFT", addFile, "RIGHT", 4, 0)
    testFile:SetScript("OnClick", function()
        StopPreview()
        previewHandle = ns.Play(strtrim(file:GetText()))
    end)

    browser:SetScript("OnHide", StopPreview)
end

function ns.ToggleBrowser()
    if not browser then Build() end
    browser:SetShown(not browser:IsShown())
    if browser:IsShown() then
        LoadData()
        Refresh()
        browser.search:SetFocus()
    end
end
