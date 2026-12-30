"""Focused Lua behavior examples for the update audit, using synthetic builders."""

import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from test_nameplates_extras_layout import run


REPO = Path(__file__).resolve().parents[2]


def read(name):
    return (REPO / name).read_bytes().replace(b'\r\n', b'\n')

def section(src, first, last):
    start = src.index(first)
    return src[start:src.index(last, start)]

class SemanticAuditExamples(unittest.TestCase):
    def test_focused_lua_contracts(self):
        run(Path(__file__).with_suffix(".lua").read_bytes())

    def test_gold_ledger_migrates_balances_and_preserves_tracking(self):
        core = read('EllesmereUI.lua')
        roster = section(core, b'function EllesmereUI.CharGUID()', b'function EllesmereUI.CharData(')
        start = core.index(b'function EllesmereUI.CharData(')
        roster += core[start:core.index(b'\nend',start)+4]
        migration = section(read('EllesmereUI_Migration.lua'), b'function EllesmereUI.RunRegisteredMigrations()', b'    if not (EllesmereUIDB.profiles')
        run(b'''
EllesmereUI = {RealmGroupName=function() return 'Realm' end}
UnitGUID=function() return 'Player-1-ABC' end
UnitName=function() return 'Tester' end
GetRealmName=function() return 'Realm' end
issecretvalue=function() return false end
time=function() return 123 end
GetMoney=function() return 900 end
local events={}
CreateFrame=function() return {
 SetScript=function() end,
 RegisterEvent=function(_,name) events[name]=true end,
 UnregisterAllEvents=function() for k in pairs(events) do events[k]=nil end end
} end
''' + roster + b'\n' + migration + b'\nend\n' + read('EllesmereUI_GoldLedger.lua') + b'''
local GL=EllesmereUI.GetGoldLedger()
EllesmereUI.RunRegisteredMigrations()
assert(EllesmereUIDB.goldLedger.tracking==false)
assert(not GL.IsTracking())
GL.Register('fixture')
assert(events.PLAYER_MONEY and not events.ACCOUNT_MONEY and not events.BANKFRAME_OPENED)
GL.SetTracking(true)
assert(EllesmereUIDB.goldLedger.tracking==true and events.ACCOUNT_MONEY)
GL.SetTracking(false)
assert(EllesmereUIDB.goldLedger.tracking==false and not events.ACCOUNT_MONEY)
EllesmereUIDB={goldLedger={warband={money=55}},characterGold={
 ['Tester-Realm']={gold=100,lastUpdated=1}, ['Tester-Other']={gold=700,lastUpdated=2}}}
assert(GL.IsTracking())
assert(GL.Chars()['Player-1-ABC'].money==100 and GL.Chars()['Tester-Other'].money==700)
assert(not GL.Chars()['Tester-Realm'] and EllesmereUIDB.goldLedger.warband.money==55)
GL.RecordCharacter(900)
assert(GL.Chars()['Player-1-ABC'].money==900 and not GL.Chars()['Tester-Realm'])
assert(EllesmereUIDB.characterGold==nil)
EllesmereUIDB={goldLedger={tracking=false}}
assert(not GL.IsTracking())
EllesmereUIDB={profiles={Prior={addons={EllesmereUIBags={enableGoldTracking=false}}}}}
assert(not GL.IsTracking() and EllesmereUIDB.goldLedger.tracking==false)
''')

    def test_raid_groups_only_imports_when_enabled_and_idle(self):
        t = read('EllesmereUIQoL/EllesmereUIQoL_RaidGroups.lua')
        run(b'''
local ns, RGStyle, data, opened, registered, removed, calls = {}, {}, {}, 0, 0, 0, 0
local db, dirty, previewDraftState
local function noop() end
local function SafeText(s) return type(s)=='string' and s or nil end
local LF, Notice, PushUndo = noop, noop, noop
local function CopyPinned(p) return p or {} end
local function ImportText(s, fmt) calls=calls+1; return {parsed=true} end
function ns.ShowRaidGroupsWindow() opened=opened+1 end
function ns.RaidGroupsNSRTDifficulty() return 'both' end
function RGStyle.NSRTNoteDifficulty() return 'heroic' end
RGStyle.CapturePinnedGuestPreferences=noop
NSAPI={RegisterCallback=function() registered=registered+1 end,
 UnregisterCallback=function() removed=removed+1 end}
''' + section(t,b'local DEFAULTS =', b'-- Options page uses')
        + section(t,b'function RGStyle.LoadNSRTInvitelist(', b'local function TransferWindow(')
        + section(t,b'function RGStyle.OnNSRTSharedNote(',b'EllesmereUI._syncRaidGroupsNotes=')
        + b'''
db=DEFAULTS
local note='EncounterID:1; Name: Example'..string.char(10)..'invitelist: Example'
RGStyle.RegisterRaidNoteUpdates()
RGStyle.OnNSRTSharedNote(note)
assert(registered==0 and opened==0 and calls==0)
db.profile.raidGroups.nsrtAutoImport=true
RGStyle.RegisterRaidNoteUpdates()
assert(registered==1)
dirty=true
RGStyle.OnNSRTSharedNote(note)
assert(opened==0 and calls==0)
dirty=false
previewDraftState={}
RGStyle.OnNSRTSharedNote(note)
assert(opened==0 and calls==0)
previewDraftState=nil
RGStyle.OnNSRTSharedNote(note)
RGStyle.OnNSRTSharedNote(note)
assert(opened==1 and calls==1)
db.profile.raidGroups.nsrtAutoImport=false
RGStyle.RegisterRaidNoteUpdates()
assert(removed==1)
''')

    def test_search_continues_after_index_job_failures(self):
        t=read('EllesmereUI_GlobalSearch.lua')
        run(b'''
local errors, builds=0,0
local function HiddenWrapper() return {Hide=function() end} end
local function print() errors=errors+1 end
local function header() end
local realWidgets, AbsorberW, ns={}, {}, {}
local _CONTENT_HEADER_METHODS={'SetHeader'}
local EllesmereUI={Widgets=realWidgets,SetHeader=header,IsDevModeActive=function() return true end,
 _SnapshotAndClearWidgetRefreshList=function() return {} end,
 _RestoreWidgetRefreshList=function() end}
''' + section(t,b'local function ReportPrebuildFailure(',b'-- Deliberately NOT run at login:')
        + b'''
local function build() builds=builds+1 end
local function fail() error('injected') end
PrebuildJob({folder='Test',page='Builder',config={buildPage=fail}})
PrebuildJob({folder='Test',page='Selector',selectorKey='b',selectorSetter=fail,config={buildPage=build}})
PrebuildJob({folder='Test',page='Restore',restoreKey='a',restoreSetter=fail,config={buildPage=build}})
PrebuildJob({folder='Test',page='Next',config={buildPage=build}})
assert(errors==3 and builds==2)
assert(EllesmereUI.SetHeader==header and EllesmereUI.Widgets==realWidgets and EllesmereUI._prebuilding==nil)
''')

    def test_aura_caster_cvar_reports_rejected_writes(self):
        t=read('EllesmereUIOptions/EUI_BlizzardSkin_Options.lua')
        run(b'''
local count, mode, value=0,'error','0'
local EllesmereUI={L=function(s) return s end,PrintError=function() count=count+1 end}
local C_CVar={GetCVar=function() return value end,SetCVar=function(_,wanted)
 if mode=='error' then error('rejected') end
 if mode=='false' then return false end
 if mode=='successful' then value=wanted end
end}
''' + section(t,b'local function AuraCasterValue()',b'\n        _, h = W:DualRow(parent, y, ttTextScaleCfg, auraCasterCfg)') + b'''
assert(auraCasterCfg.setValue(true)==false and not auraCasterCfg.getValue())
mode='false'
assert(auraCasterCfg.setValue(true)==false and not auraCasterCfg.getValue())
mode='unchanged'
assert(auraCasterCfg.setValue(true)==false and not auraCasterCfg.getValue())
mode='successful'
assert(auraCasterCfg.setValue(true)~=false and auraCasterCfg.getValue())
assert(auraCasterCfg.setValue(false)~=false and not auraCasterCfg.getValue())
assert(count==3)
C_CVar=nil
assert(auraCasterCfg.disabled() and not auraCasterCfg.getValue())
assert(auraCasterCfg.setValue(true)==false and count==4)
''')

    def test_nsrt_migration_only_updates_existing_profiles_once(self):
        source = read("EllesmereUI_Migration.lua")
        engine = section(source, b"local _migrations", b"-- A spec's Cooldown Manager")
        migration = section(source, b"-- The old true default", b"-- Hovercast macro")
        run(b"""
EllesmereUI = {}
GetTime = function() return 1 end
""" + engine + migration + b"""
local off = { nsrtAutoImport = false, size = 14 }
local on = { nsrtAutoImport = true, size = 16 }
local legacy = { size = 18 }
EllesmereUIDB = { profiles = {
    Off = { addons = { EllesmereUIQoL = { raidGroups = off } } },
    On = { addons = { EllesmereUIQoL = { raidGroups = on } } },
    Legacy = { addons = { EllesmereUIQoL = { raidGroups = legacy } } },
    Stripped = { addons = { AnotherAddon = { saved = 3 } } },
} }
EllesmereUI.RunRegisteredMigrations()
assert(off.nsrtAutoImport == false and off.size == 14)
assert(on.nsrtAutoImport == true and on.size == 16)
assert(legacy.nsrtAutoImport == true and legacy.size == 18)
local stripped = EllesmereUIDB.profiles.Stripped.addons
assert(stripped.EllesmereUIQoL.raidGroups.nsrtAutoImport == true)
assert(stripped.AnotherAddon.saved == 3)
EllesmereUIDB.profiles.New = {}
legacy.nsrtAutoImport = false
EllesmereUI.RunRegisteredMigrations()
assert(EllesmereUIDB.profiles.New.addons == nil)
assert(legacy.nsrtAutoImport == false)
EllesmereUIDB = nil
EllesmereUI.RunRegisteredMigrations()
EllesmereUIDB.profiles = { Default = {} }
EllesmereUI.RunRegisteredMigrations()
assert(EllesmereUIDB.profiles.Default.addons == nil)
""")


    def test_bags_gold_character_management_only_changes_gold(self):
        bags = read("EllesmereUIOptions/EUI_Bags_Options.lua")
        rows = section(bags, b"local function AddGoldCharacterRows", b"local initFrame")
        run(b"""
local popup, writes, redraws, notified = nil, 0, 0, 0
local owner = {}
local current = "Player-1-A"
local roster = {
    [current] = { name="Twin", realm="One", gold={money=100, updated=4, alias="Twin-One"}, bags={item=7} },
    ["Player-2-B"] = { name="Twin", realm="Two", gold={money=200}, bank={item=8} },
    ["Old-Three"] = { name="Old", realm="Three", gold={money=300}, other={value=9} },
    ["Solo-Four"] = { name="Solo", realm="Four", gold={money=400} },
}
local source = {
    ["Twin-One"] = {money=100, details={character="Twin",realm="One"}},
    ["Outside-Five"] = {money=500, details={character="Outside",realm="Five"}},
}
Syndicator = {API = {IsReady=function() return true end,
    GetAllCharacters=function() return {"Twin-One", "Outside-Five"} end,
    GetCurrentCharacter=function() return "Twin-One" end,
    GetByCharacterFullName=function(key) return source[key] end}}
EllesmereUIDB = { goldLedger={tracking=true, factionMode="all", warband={money=800}}, bags={saved=true} }
EllesmereUI = {
    Chars=function() return roster end,
    CharGUID=function() return current end,
    CharData=function(field)
        local c = roster[current]
        c[field] = c[field] or {}
        return c[field]
    end,
    ShowConfirmPopup=function(_, opts) popup=opts end,
    Lf=function(_, names) return names end,
    _NotifySettingWrite=function(frame) assert(frame==owner); writes=writes+1 end,
    RefreshPage=function() redraws=redraws+1 end,
}
GetMoney=function() return 101 end
time=function() return 9 end
CreateFrame=function() return {
    SetScript=function() end, RegisterEvent=function() end, UnregisterAllEvents=function() end,
} end
""" + read("EllesmereUI_GoldLedger.lua") + rows + b"""
local GL=EllesmereUI.GetGoldLedger()
GL.Register("fixture", function(event)
    assert(event=="GOLD_LEDGER_CHANGED")
    notified=notified+1
end)
local function total()
    local amount=0
    for _, row in pairs(GL.ShownChars()) do amount=amount+row.money end
    return amount
end
local rows={{label="Show Coins"}, {label="Factions"}}
AddGoldCharacterRows(rows, owner)
assert(#rows==4 and rows[1].label=="Show Coins" and rows[2].label=="Factions")
local shown, deletion = rows[3], rows[4]
local baseline=total()
assert(shown.label=="Shown Characters" and shown.countLabel=="always")
assert(shown.get(current) and shown.get("Outside-Five"))
shown.set(current, false); shown.onChanged()
assert(total()==baseline-roster[current].gold.money and roster[current].gold.hidden==true)
local rebuilt={}
AddGoldCharacterRows(rebuilt)
assert(not rebuilt[1].get(current))
GL.RecordCharacter(125)
assert(not shown.get(current) and roster[current].gold.money==125)
shown.items()[2].onClick()
assert(total()==0 and GL.IsTracking())
shown.items()[1].onClick()
assert(total()==1525)
local action=deletion.items()[1]
assert(action.lockedFn())
deletion.set(current,true)
assert(not action.lockedFn())
action.onClick()
assert(popup and popup.message:find("Twin - One",1,true))
assert(not popup.message:find("Twin - Two",1,true))
assert(roster[current].gold and writes==0) -- cancel discards the confirmation
popup=nil
deletion.set("Old-Three",true)
action.onClick()
assert(popup.message:find("Old - Three",1,true))
popup.onConfirm()
assert(not roster[current].gold and not roster["Old-Three"].gold)
assert(roster[current].bags.item==7 and roster["Player-2-B"].bank.item==8)
assert(roster["Old-Three"].other.value==9 and roster["Player-2-B"].gold.money==200)
assert(not GL.Chars()["Twin-One"] and source["Twin-One"].money==100)
assert(total()==1100 and writes==1 and redraws==1)
deletion.set("Solo-Four",true)
deletion.items()[1].onClick()
popup.onConfirm()
assert(not roster["Solo-Four"].gold and total()==700)
assert(roster["Player-2-B"].gold.money==200 and source["Outside-Five"].money==500)
assert(EllesmereUIDB.goldLedger.warband.money==800 and EllesmereUIDB.bags.saved)
GL.RecordCharacter(75)
assert(GL.Chars()[current].money==75 and not GL.Chars()[current].hidden and total()==775)
assert(not GL.Chars()["Twin-One"] and notified==5)
""")


    def test_gold_management_inventory_is_independent_of_display_filters(self):
        bags = read("EllesmereUIOptions/EUI_Bags_Options.lua")
        rows = section(bags, b"local function AddGoldCharacterRows", b"local initFrame")
        run(b"""
local roster = {
    ["Player-1-A"] = { name="Twin", realm="Home", faction="Alliance", level=90, gold={money=100} },
    ["Player-2-B"] = { name="Twin", realm="Connected", faction="Horde", level=17, gold={money=200,hidden=true} },
    ["Legacy-Distant"] = { name="Legacy", realm="Distant", faction="Horde", level=1, gold={money=0} },
    ["Player-4-D"] = { name="WithoutGold", realm="Home", faction="Alliance", level=90 },
}
local source = {
    ["Twin-Home"] = {money=100,details={character="Twin",realm="Home"}},
    ["Twin-Remote"] = {money=300,details={character="Twin",realm="Remote",faction="Horde",level=4}},
    ["External-Far"] = {money=400,details={character="External",realm="Far",faction="Alliance",level=7,show={gold=false}}},
    ["Unavailable-Far"] = {details={character="Unavailable",realm="Far"}},
    ["KeyOnly-Remote"] = {money=0,details={level=9}},
}
EllesmereUI = { IS_FOREVER=true, Chars=function() return roster end,
    CharGUID=function() return "Player-1-A" end, RealmRulesetSuffix=function() end }
EllesmereUIDB = {goldLedger={tracking=true,factionMode="faction",hiddenOthers={["Twin-Remote"]=true}}}
UnitFactionGroup = function() return "Alliance" end
Syndicator = {API = {
    IsReady=function() return true end,
    GetAllCharacters=function() return {"Twin-Home", "External-Far"} end,
    GetByCharacterFullName=function(key) return key ~= "Twin-Remote" and source[key] or nil end,
}}
SYNDICATOR_DATA = { Characters=source, Guilds={ ["Guild-Home"]=source["Twin-Home"] },
    Warband=source["Twin-Remote"] }
""" + read("EllesmereUI_GoldLedger.lua") + rows + b"""
local GL=EllesmereUI.GetGoldLedger()
local list=GL.Inventory()
assert(list["Player-1-A"] and list["Player-2-B"] and list["Legacy-Distant"])
assert(list["Twin-Remote"] and list["External-Far"] and list["KeyOnly-Remote"].realm=="Remote")
assert(not list["Twin-Home"] and not list["Guild-Home"] and not list["Player-4-D"] and not list["Unavailable-Far"])
assert(not GL.Chars()["Twin-Remote"] and not GL.Chars()["External-Far"])
assert(not GL.FactionChars(GL.ShownChars())["Legacy-Distant"])
local cfg={}
AddGoldCharacterRows(cfg,{})
local items=cfg[1].items()
local selected,n,labels=0,0,{}
for _,item in ipairs(items) do
    if item.key then
        n=n+1
        if cfg[1].get(item.key) then selected=selected+1 end
        labels[item.label]=true
    end
end
assert(cfg[1].countLabel=="always" and n==6 and selected==4)
assert(labels["Twin - Home"] and labels["Twin - Connected"] and labels["Twin - Remote"])
cfg[1].set("Twin-Remote",true)
assert(GL.IsShown("Twin-Remote"))
cfg[1].set("External-Far",false)
assert(not GL.IsShown("External-Far") and GL.Inventory()["External-Far"])
assert(source["External-Far"].details.show.gold == false)
local deletable={}
for _,item in ipairs(cfg[2].items()) do if item.key then deletable[item.key]=true end end
assert(deletable["Player-1-A"] and deletable["Player-2-B"] and deletable["Legacy-Distant"])
assert(not deletable["Twin-Remote"] and not deletable["External-Far"])
assert(not GL.DeleteHistory({["Twin-Remote"]=true}) and source["Twin-Remote"].money==300)
""")


    def test_invite_tools_scrollbars_follow_each_list_viewport(self):
        core = read("EllesmereUI.lua")
        scrollbar = section(core, b"function EllesmereUI.AttachSmoothScrollbar(", b"-- Utility functions")
        invite = read("EllesmereUIQoL/EllesmereUIQoL_InviteToolsList.lua")
        attach = section(invite, b"local function AttachInviteListScrollbar", b"function IL:CreateFrame()")
        self.assertEqual(invite.count(b"= AttachInviteListScrollbar("), 3)
        for content in (b"hcontent", b"fcontent", b"acontent"):
            self.assertIn(b"size" + content + b"(#list *", invite)
        run(b"""
local EllesmereUI = { PadHint=function() end, PadCP=function() return false end,
    PadInUse=function() return false end }
local math_max = math.max
local methods = {}
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.h or math.max(0, self.parent:GetHeight()-8) end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.h=h end
function methods:SetVerticalScroll(v) self.offset=v end
function methods:GetVerticalScroll() return self.offset end
function methods:GetFrameLevel() return self.level end
function methods:SetFrameLevel(v) self.level=v end
function methods:Hide() self.shown=false end
function methods:Show()
    local was=self.shown
    self.shown=true
    if not was and self.hooks.OnShow then self.hooks.OnShow(self) end
end
function methods:SetScript(k, fn) self.scripts[k]=fn end
function methods:GetScript(k) return self.scripts[k] end
function methods:HookScript(k, fn) self.hooks[k]=fn end
function methods:EnableMouse() end
function methods:EnableMouseWheel() end
function methods:RegisterForDrag() end
function methods:ClearAllPoints() end
function methods:SetPoint(_, _, _, _, y) self.thumbY=y end
function methods:GetEffectiveScale() return 1 end
local function Frame(_, _, parent)
    local f=setmetatable({parent=parent, scripts={}, hooks={}, children={},
        shown=true, width=200, offset=0, level=0},{__index=methods})
    if parent then parent.children[#parent.children+1]=f end
    return f
end
local POOL={CreateFrame=Frame}
local CreateFrame=Frame
local function SolidTex() return {SetAllPoints=function() end} end
local mouseY=0
local function GetCursorPosition() return 0, mouseY end
local function IsMouseButtonDown() return true end
""" + scrollbar + attach + b"""
local allowed=true
local function List()
    local sf=Frame()
    sf.h=100
    local content=Frame()
    local set=AttachInviteListScrollbar(sf, content, 40, function() return allowed end)
    local track=sf.children[1]
    return sf,content,set,track,track.children[1]
end
local history,hc,hs,ht,thumb=List()
local friends,fc,fs,ft=List()
local factions,ac,as,at=List()
hs(0); fs(60); as(100)
assert(not ht.shown and not ft.shown and not at.shown)
assert(hc.width==200 and fc.width==200 and ac.width==200)
hs(250); fs(101); as(80)
assert(ht.shown and ft.shown and not at.shown)
assert(hc.width==193 and fc.width==193 and ac.width==200)
assert(math.abs(thumb:GetHeight()-92*100/250)<0.001 and thumb.thumbY==0)
history.scripts.OnMouseWheel(history,-10)
assert(history.offset==150 and thumb.thumbY<0 and friends.offset==0)
hs(130)
assert(history.offset==30 and ht.shown)
hs(130)
assert(history.offset==30)
history.h=130
history.hooks.OnSizeChanged(history)
assert(history.offset==0 and not ht.shown and hc.width==200)
history.h=100
history.hooks.OnSizeChanged(history)
assert(ht.shown)
history.scripts.OnMouseWheel(history,-1)
assert(history.offset==30)
history.scripts.OnMouseWheel(history,100)
assert(history.offset==0 and thumb.thumbY==0)
thumb.scripts.OnMouseDown(thumb,"LeftButton")
mouseY=-500
thumb.scripts.OnUpdate(thumb)
assert(history.offset==30)
thumb.scripts.OnMouseUp(thumb,"LeftButton")
assert(not thumb.scripts.OnUpdate)
allowed=false
history.scripts.OnMouseWheel(history,100)
thumb.scripts.OnMouseDown(thumb,"LeftButton")
assert(history.offset==30 and not thumb.scripts.OnUpdate)
allowed=true
history:Hide()
hs(20)
history:Show()
assert(history.offset==0 and not ht.shown and hc.width==200 and ft.shown)
fs(100); as(180)
assert(not ft.shown and at.shown and factions.offset==0)
""")


    def test_click_to_edit_exit_reopens_options_after_leaving(self):
        source = read("EllesmereUIOptions/EUI_ClickToEdit.lua")
        handler = section(source, b'    exit:SetScript("OnClick",', b"    -- The card fits")
        run(b"""
local left, opened
local CTE = { Leave = function() left = true end }
local EUI = { Show = function(self) assert(self and left); opened = true end }
local exit = { SetScript = function(_, event, cb) assert(event == "OnClick"); cb() end }
""" + handler + b"assert(left and opened)")

    def test_undo_redo_require_committed_values_before_advancing(self):
        source = read("EllesmereUIOptions/EUI_Options_Undo.lua")
        apply = section(source, b"local function Apply(e, side)", b"local function StartRedoTimer()")
        base = section(source, b"local baseHeld = false", b'-- side: "old"')
        redo = section(source, b"Redo = function(index)", b"--  Undo")
        run(b"""
local value, errors = 2, 0
local EllesmereUI = { RefreshPage = function() end, GetActiveProfileName = function() return "Default" end }
local popupWhileApplying
local function Seen() end
local function DropNavHighlight() end
local function geterrorhandler() return function() errors = errors + 1 end end
local function Holds(e, side) return e.get() == e[side][1] end
local function Current(e) return Holds(e, "new") end
local function InCombatLockdown() return false end
local SessionActive, EditorActive, PickerOpen = InCombatLockdown, InCombatLockdown, InCombatLockdown
local btn = { IsVisible = function() return true end }
local function OpenStep() return true, true end
local function UpdateButton() end
local function Trim() end
local function HideRedoHistory() end
local function HideCard() end
local gen, list, redoList = 1, {}, {}
local manager, baseCalls
local function LiveManager() return manager end
local function WayBack() return function() end end
function EllesmereUI.SpecOverrides_BaseManagers(on)
    baseCalls[#baseCalls + 1] = on
end
""" + base + apply + redo + b"""
local step = {
    kind = "slider", old = { n = 1, 1 }, new = { n = 1, 2 },
    get = function() return value end, set = function(v) value = v end,
    gen = 1, profile = "Default",
}
assert(Apply(step, "old") ~= false and value == 1)
redoList[1] = step
local function reject(fn)
    step.set = fn
    assert(not Redo(1) and value == 1 and redoList[1] == step and not list[1])
end
reject(function() return false end)
reject(function() end)
reject(function() error("rejected") end)
assert(errors == 1)
reject(function() popupWhileApplying = true end)
step.set = function(v) value = v end
assert(Redo(1) and value == 2 and not redoList[1] and list[1] == step)
value, manager, baseCalls = 1, {}, {}
step.import = true
redoList[1], list[1] = step, nil
Redo(1)
assert(value == 2 and not redoList[1] and list[1] == step)
assert(#baseCalls == 2 and baseCalls[1] == true and baseCalls[2] == false)
""")

    def test_clean_merge_can_break_a_fork_caller_in_another_file(self):
        git = shutil.which("git")
        self.assertIsNotNone(git, "Git is required for the semantic audit fixture")
        with tempfile.TemporaryDirectory(prefix="eui-semantic-audit-") as directory:
            root = Path(directory)

            def command(*args):
                return subprocess.run(
                    [git, "-c", "core.hooksPath=no-hooks", *args], cwd=root,
                    capture_output=True, text=True, check=True, timeout=30,
                ).stdout

            def commit(message):
                command("add", "-A")
                command("commit", "--quiet", "--no-gpg-sign", "-m", message)

            provider = root / "Bags.lua"
            caller = root / "CurrencyCount.lua"
            command("init", "--quiet", "--initial-branch=fork")
            command("config", "user.name", "Semantic Audit Fixture")
            command("config", "user.email", "fixture@example.invalid")
            provider.write_bytes(b"function currencyCount() return 7 end\n")
            commit("Add upstream currency provider")
            command("branch", "incoming")
            caller.write_bytes(b"function refreshCurrency() return currencyCount() end\n")
            commit("Add fork currency display")
            run(provider.read_bytes() + caller.read_bytes() + b"assert(refreshCurrency() == 7)")

            command("switch", "--quiet", "incoming")
            provider.write_bytes(b"function countCurrency() return 7 end\n")
            commit("Rename upstream currency provider")
            command("switch", "--quiet", "fork")
            command("merge", "--no-commit", "--no-ff", "incoming")
            self.assertEqual(command("ls-files", "-u"), "")
            self.assertEqual(command("diff", "--cached", "--name-only").strip(), "Bags.lua")
            run(
                provider.read_bytes() + caller.read_bytes() +
                b"assert(countCurrency() == 7)\n"
                b"assert(not pcall(refreshCurrency), 'Expected the surviving caller to fail')\n"
            )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("--root", type=Path, default=REPO)
    args, unittest_args = parser.parse_known_args()
    REPO = args.root.resolve()
    unittest.main(argv=[__file__, *unittest_args])
