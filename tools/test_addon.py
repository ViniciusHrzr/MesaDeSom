import glob
import os
import time

from lupa import lua51

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

WOW_STUBS = r"""
frames, played, sent = {}, {}, {}
local now = 0

local methods = {}
function methods:SetScript(k, f) self.scripts[k] = f end
function methods:GetScript(k) return self.scripts[k] end
function methods:SetText(t) self.text = t end
function methods:GetText() return self.text end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:SetShown(v) self.shown = v and true or false end
function methods:IsShown() return self.shown end
function methods:SetChecked(v) self.checked = v end
function methods:GetChecked() return self.checked end
function methods:Enable() self.enabled = true end
function methods:Disable() self.enabled = false end
function methods:Click(button) self.scripts.OnClick(self, button or "LeftButton") end
function methods:CreateFontString() return Stub() end
function methods:CreateTexture() return Stub() end
function methods:GetCenter() return 0, 0 end
function methods:GetEffectiveScale() return 1 end

function Stub()
    local o = { scripts = {}, shown = true, text = "" }
    return setmetatable(o, { __index = function(_, k) return methods[k] or function() end end })
end

function CreateFrame(_, name, parent, template)
    local o = Stub()
    o.shown = true
    frames[#frames + 1] = o
    if name then _G[name] = o end
    return o
end

UIParent, Minimap, GameTooltip, UIErrorsFrame = Stub(), Stub(), Stub(), Stub()
UISpecialFrames, SlashCmdList = {}, {}
LE_PARTY_CATEGORY_INSTANCE = 2
tinsert, tremove = table.insert, table.remove
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function GameTooltip_Hide() end
function PlaySoundFile(f) played[#played + 1] = f return true, #played end
function StopSound() end
function IsInGroup(c) return c == nil end
function IsInRaid() return false end
function Ambiguate(s) return s end
function UnitName() return "Eu" end
function GetTime() return now end
function SetTime(t) now = t end
function GetCursorPosition() return 0, 0 end
C_Timer = { After = function(_, f) f() end }
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() end,
    SendAddonMessage = function(p, m, c) sent[#sent + 1] = { p, m, c } end,
}
"""


def main():
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(WOW_STUBS)
    g = lua.globals()

    def load(path, *args):
        with open(path, encoding="utf8") as f:
            chunk = g.loadstring(f.read(), "@" + os.path.basename(path))
        assert not isinstance(chunk, tuple), chunk
        chunk(*args)

    data_files = sorted(glob.glob(os.path.join(ROOT, "MesaDeSom_Sounds", "Data*.lua")))
    g.C_AddOns = lua.table(LoadAddOn=lambda name: [load(p) for p in data_files] and True)

    ns = lua.table()
    for name in ("MesaDeSom.lua", "Browser.lua"):
        load(os.path.join(ROOT, "MesaDeSom", name), "MesaDeSom", ns)

    events = next(f for f in g.frames.values() if f.scripts.OnEvent)

    def on_event(*args):
        events.scripts.OnEvent(events, *args)
    on_event("ADDON_LOADED", "MesaDeSom")
    db = g.MesaDeSomDB
    assert db.sounds[1].name == "Numa boa" and db.sounds[1].file == "558140"

    ns.ToggleBoard()
    board = g.MesaDeSomBoard
    board.buttons[1].Click(board.buttons[1])
    assert list(g.played.values()) == [558140]
    assert list(g.sent[1].values()) == ["MesaDeSom", "558140", "PARTY"]

    t = time.time()
    ns.ToggleBrowser()
    print("índice carregado em %.1fs, %d pastas" % (time.time() - t, len(g.MesaDeSomSoundData)))
    browser = g.MesaDeSomBrowser
    browser.search.text = "peon yes4"
    t = time.time()
    browser.search.scripts.OnEnterPressed(browser.search)
    print("busca em %.2fs" % (time.time() - t))
    row = browser.rows[1]
    assert row.shown and row.text.text.startswith("peonyes4.ogg"), row.text.text
    row.scripts.OnClick(row)
    assert browser.name.text == "peonyes4" and browser.add.enabled
    browser.add.Click(browser.add)
    assert len(db.sounds) == 2 and db.sounds[2].file == "558140"

    played_before = len(g.played)
    g.SetTime(100)
    on_event("CHAT_MSG_ADDON", "MesaDeSom", "12345", "PARTY", "Outro")
    on_event("CHAT_MSG_ADDON", "MesaDeSom", "999", "PARTY", "Outro")
    on_event("CHAT_MSG_ADDON", "MesaDeSom", "../../x.mp3", "PARTY", "Terceiro")
    on_event("CHAT_MSG_ADDON", "MesaDeSom", "777", "PARTY", "Eu")
    assert list(g.played.values())[played_before:] == [12345], list(g.played.values())

    ns.AddSound("meu", "meu som.mp3")
    assert db.sounds[3].file == "meu som.mp3"
    assert not ns.AddSound("ruim", "..\\x.mp3")

    print("ok")


if __name__ == "__main__":
    main()
