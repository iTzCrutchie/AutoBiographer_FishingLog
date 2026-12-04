"""Lua 5.1 integration checks. Run from the workspace with lupa installed.

python AutoBiographer_FishingLog/Tests/run.py
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / '.abfl-tools'))
from lupa.lua51 import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
PRELUDE = r'''
time, date = os.time, os.date
local now = 1796300000
function GetServerTime() return now end
function UnitName() return "Angler" end
function GetRealmName() return "Forever" end
function issecretvalue(x) return type(x) == "table" and x.secret == true end
function InCombatLockdown() return false end
SlashCmdList, frames, messages, timers = {}, {}, {}, {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) messages[#messages+1] = text end }
C_Timer = { After = function(_, callback) timers[#timers+1] = callback end }
C_AddOns = { GetAddOnMetadata = function() return "fixture" end }
function CreateFrame()
    local f = { RegisterEvent = function() end, SetScript = function(self, _, fn) self.callback = fn end }
    frames[#frames+1] = f
    return f
end
function hooksecurefunc(owner, key, callback)
    local original = owner[key]
    owner[key] = function(...)
        local values = {original(...)}
        callback(...)
        return unpack(values)
    end
end
HelperFunctions = { TimestampToDateString = function(t) return tostring(t) end }
AutoBiographer_Settings = { Options = {} }
TheFishingLogChar = {
 profile = {journal = {[6291]={c=3,b=12,s=12,firstCatch={at=1796000000,key="a1",name="Mirror Lake",map=1429,x=.2,y=.4}}},
 bountyProgress = {day={[20789]={score=12}}},
 bountyRewardResults = {day={period=20789,place=2,score=12,xp=100,at=1796250000}}},
 records = {a1={[6291]={weight=12, name="Brilliant Smallfish", when=1796000000,specimen=true}}},
 history = {{when=1796100000,solo=true,sub="Mirror Lake",zone="Elwynn Forest",duration=120,count=3,biggest=12,biggestName="Brilliant Smallfish",specimens=1},
 {when=1796200000,mode="biggest",host="Friend",sub="Mirror Lake",place=2,players=4,count=8}}
}
TheFishingLogDB = {fishNames={[6291]="Brilliant Smallfish"},spotNames={a1="Mirror Lake"},
 spotWhere={a1={map=1429,x=.2,y=.4}},spots={a1={fish={[6291]={h="Angler",w=12,t=1796000000,s=true}},season={},seasonID=1}}}
local listeners = {}
TheFishingLog = {cdb=TheFishingLogChar,db=TheFishingLogDB,
 IsMe=function(_,name) return name=="Angler" end,
 On=function(_,event,fn) listeners[event]=fn end,
 Fire=function(self,event,...) if listeners[event] then listeners[event](self,...) end end,
 CheckSpotRecord=function() end,
 StopSession=function() end,
 CheckBountyRewards=function() end}
function Snapshot(v)
 if type(v)~="table" then return type(v)..":"..tostring(v) end
 local a={} for k,x in pairs(v) do a[#a+1]=Snapshot(k).."="..Snapshot(x) end
 table.sort(a) return "{"..table.concat(a,",").."}"
end
function SaveLiteral(v)
 if type(v)=="string" then return string.format("%q",v) end
 if type(v)~="table" then return tostring(v) end
 local fields={} for k,x in pairs(v) do fields[#fields+1]="["..SaveLiteral(k).."]="..SaveLiteral(x) end
 return "{"..table.concat(fields,",").."}"
end
'''
lua.execute(PRELUDE)

def load(relative, *args, runtime=None):
    runtime = runtime or lua
    text = (ROOT / relative).read_text(encoding='utf-8-sig')
    fn = runtime.eval('function(source, label) return assert(loadstring(source, label)) end')(text, '@'+relative)
    return fn(*args)

# Use the real event constructor, event writer, index, detectors, grammar and weaver.
for file in ['Enum.lua', 'Classes/Event.lua', 'Classes/CampfireTales.lua', 'Controller.lua']:
    load('AutoBiographer/' + file)
lua.execute('AutoBiographer_Controller.CharacterData = {Events={}, Catalogs={}}')
for file in ['Core.lua', 'Compat.lua', 'Index.lua', 'Arcs.lua', 'Grammar.lua', 'Weaver.lua', 'Hooks.lua']:
    load('AutoBiographer_StoryWeaver/' + file)

ns = lua.table()
lua.execute('OriginalGetMemory = CampfireTales.GetMemory')
base = ROOT / 'AutoBiographer_FishingLog'
for file in ['Core/Init.lua', 'Core/Utils.lua', 'Modules/FishingLogHook.lua',
             'Modules/AutoBiographerHook.lua', 'Modules/StoryWeaverHook.lua', 'Core/Core.lua']:
    load('AutoBiographer_FishingLog/' + file, 'AutoBiographer_FishingLog', ns)
lua.globals().bridge = ns
lua.execute(r'''
frames[#frames]:callback("PLAYER_LOGIN")
assert(bridge.ready, "initialization")
local before = Snapshot({AutoBiographer_FishingLogDB,TheFishingLogChar,TheFishingLogDB,AutoBiographer_Controller.CharacterData})
local pending = bridge.Writer:Sync(true)
assert(pending >= 7, "backfill fixture should contain milestones")
assert(before == Snapshot({AutoBiographer_FishingLogDB,TheFishingLogChar,TheFishingLogDB,AutoBiographer_Controller.CharacterData}), "dry run mutated storage")
local written = bridge.Writer:Sync(false)
assert(written == pending, "dry run and sync disagree")
assert(bridge.Writer:Sync(false) == 0, "repeat backfill duplicated entries")
for _, callback in ipairs(timers) do callback() end
local events = AutoBiographer_Controller:GetEvents()
assert(#events == written, "login replay duplicated entries")
local arcs, catalogs = AutoBiographer_StoryWeaver.Weaver.TopArcs()
assert(#arcs > 0, "fishing arcs absent")
for _, arc in ipairs(arcs) do
 assert(arc.Kind == "FishingLog")
 for _, tone in ipairs({"Heroic","Wry","Silly"}) do
  local tale = AutoBiographer_StoryWeaver.Weaver.Weave(arc, 17, tone, catalogs, {})
  assert(tale and #tale.Text<=255, "real StoryWeaver failed to weave "..arc.Key.."/"..tone)
  assert(not tale.Text:find("{",1,true), "unresolved story slot")
 end
end
local count = #events
local catch = {itemID=6291,name="Brilliant Smallfish",weight=5,at=1796300000,spot={key="a1",name="Mirror Lake"}}
TheFishingLog:Fire("TFL_CATCH",catch)
assert(#events == count, "routine catch spam")
bridge.db.filters.catches = true
local second = {itemID=6291,name="Brilliant Smallfish",weight=6,at=1796300000,spot={key="a1",name="Mirror Lake"}}
TheFishingLog:Fire("TFL_CATCH",second)
assert(#events == count+1, "opt-in catch absent")
TheFishingLog:Fire("TFL_CATCH",second)
assert(#events == count+1, "same callback object duplicated")
TheFishingLog:Fire("TFL_CATCH",{itemID=6291,test=true,specimen=true,spot={}})
assert(#events == count+1, "test catch leaked")
bridge.db.filters.catches = false
TheFishingLogChar.records.a1[6291] = {weight=15,name="Brilliant Smallfish",when=1796300001}
TheFishingLogDB.spots.a1.fish[6291] = {h="Angler",w=15,t=1796300001}
TheFishingLog:CheckSpotRecord({recordAllTime=true})
assert(#events == count+3, "delayed record/PB not captured")
TheFishingLog:CheckSpotRecord({recordAllTime=true})
assert(#events == count+3, "delayed record duplicated")
local saved = bridge.character.synced
bridge.character.synced = {}
assert(bridge.Writer:Sync(false)==0, "embedded IDs failed to recover lost ledger")
bridge.character.synced = saved
AutoBiographer_EventWindow = {QueueRefresh=function() error("refresh failure fixture") end}
TheFishingLogChar.records.a1[6291] = {weight=18,name="Brilliant Smallfish",when=1796300002}
assert(bridge.Writer:Sync(false)==1, "partial AddEvent write not detected")
assert(bridge.Writer:Sync(false)==0, "partial write duplicated")
AutoBiographer_EventWindow = nil
bridge.db.filters.species = false
TheFishingLogChar.profile.journal[9999] = {c=1,b=0,s=0}
assert(bridge.Writer:Sync(false)==0, "disabled filter imported")
bridge.db.filters.species = true
assert(bridge.Writer:Sync(false)==1, "re-enabled filter not backfilled")
local serialized = Snapshot({AutoBiographer_FishingLogDB,TheFishingLogChar,TheFishingLogDB,events})
SlashCmdList.ABFL("dryrun")
assert(serialized == Snapshot({AutoBiographer_FishingLogDB,TheFishingLogChar,TheFishingLogDB,events}), "slash dryrun mutated data")
SlashCmdList.ABFL("status")
assert(bridge.ID("a:b", "c") ~= bridge.ID("a", "b:c"), "ID delimiter collision")
assert(bridge.Number({secret=true})==nil, "secret value accepted")
assert(bridge.Writer:Sync(false)==0)
print("PASS: Lua 5.1 syntax; real AutoBiographer writer and StoryWeaver weaving; dryrun; backfill; live hooks; filters; idempotence; partial-write recovery")
''')

lua.execute(r'''
local writer, stories = bridge.Writer, bridge.Stories
assert(bridge.db.sessions.minSeconds==120 and bridge.db.sessions.minFish==3)
assert(writer:Duration(43)=="under a minute")
assert(writer:Duration(1576)=="26 minutes")
assert(writer:Duration(3900)=="just over an hour")
assert(writer:Duration(6600)=="an hour and 50 minutes")
local session={id="sample-session",category="sessions",duration=1576,count=14,specimens=0,
 fish="Raw Rockscale Cod",weight=6.13,spot="Booty Bay",at=1796200000}
local text=writer:Describe(session,1)
assert(text:find("26 minutes",1,true) and text:find("14 fish",1,true) and text:find("6.13-pound Raw Rockscale Cod",1,true))
assert(not text:find("0 specimens",1,true) and not text:find(";",1,true))
assert(writer:Describe(session)==writer:Describe(session), "unstable prose")
local short={id="tiny",category="sessions",duration=43,count=3,spot="Tidefury Cove",specimens=0}
assert(not writer:Eligible(short), "trivial session imported")
short.specimens=1; assert(writer:Eligible(short), "specimen exception missing")
short.specimens=0; short.personalBest=true; assert(writer:Eligible(short), "PB exception missing")
short.personalBest=nil; short.highlights={recordStats={all=1}}; assert(writer:Eligible(short), "record exception missing")
short.highlights=nil; short.duration=300; short.count=2; assert(not writer:Eligible(short), "fish minimum missing")
local actualPB={category="sessions",duration=43,count=1,spot="Mirror Lake",at=1796300003,highlights={elapsed=43}}
assert(writer:Eligible(actualPB), "source PB timestamp exception missing")
actualPB.spot="Another Lake"; assert(not writer:Eligible(actualPB), "unrelated PB exempted session")
SlashCmdList.ABFL("config minseconds 30")
SlashCmdList.ABFL("config minfish 2")
assert(writer:Eligible(short), "threshold configuration ignored")
SlashCmdList.ABFL("config minseconds 120")
SlashCmdList.ABFL("config minfish 3")
local cases={session,
 {id="personal",category="bests",fish="Raw Striped Head Trout",weight=21.26,spot="Booty Bay"},
 {id="specimen",category="bests",specimen=true,text="Reeled in a rare specimen:",fish="Raw Striped Head Trout",weight=21.26},
 {id="specimen-best",category="bests",specimen=true,text="Rare specimen best: (updated saved snapshot)",fish="Raw Striped Head Trout",weight=21.26},
 {id="record",category="records",fish="Raw Rockscale Cod",weight=6.13,spot="Booty Bay",king=true},
 {id="bounty",category="competitions",bounty="day",score=18,place=2},
 {id="match",category="competitions",spot="Booty Bay",place=2,players=9},
 {id="card",category="species",fish="Raw Rockscale Cod",spot="Booty Bay"},
 {id="catch",category="catches",fish="Raw Rockscale Cod",weight=6.13,spot="Booty Bay"},
 {id="season",category="sessions",kind="season",highlights={records=4,kings=1}}}
for _,detail in ipairs(cases) do
 local variations={}
 for variation=1,6 do
  local prose=writer:Describe(detail,variation)
  assert(not prose:find("Fishing Log:",1,true) and not prose:find("snapshot",1,true))
  assert(not prose:find("0 specimens",1,true) and not prose:find(";",1,true))
  variations[prose]=true
 end
 local distinct=0 for _ in pairs(variations) do distinct=distinct+1 end
 assert(distinct==6,"missing prose variations for "..detail.id)
 local event=CustomEvent.New(1796200000,nil,"Fishing Log: old raw telemetry (updated saved snapshot)")
 event.ABFL={Version=1,ID=detail.id,Category=detail.category,Detail=detail}
 local arc=stories:Arc({Event=event,Index=1},detail)
 local titles, texts={},{}
 for _,tone in ipairs({"Heroic","Wry","Silly"}) do
  for seed=1,12 do
   local tale=AutoBiographer_StoryWeaver.Weaver.Weave(arc,seed,tone,{}, {})
   assert(tale and #tale.Text<=255 and #tale.Title<=60,"weaving/budget failed for "..detail.id)
   assert(not tale.Text:find("snapshot",1,true) and not tale.Text:find("Fishing Log:",1,true))
   assert(not tale.Text:find("{",1,true),"unresolved slots")
   titles[tale.Title],texts[tale.Text]=true,true
  end
 end
 local n=0 for _ in pairs(titles) do n=n+1 end assert(n>1,"titles do not vary")
 local nativeMemory=CampfireTales.GetMemory(event,{}, {})
 assert(nativeMemory and nativeMemory.Title~="A recorded memory", "native memory fallback persists")
 assert(#nativeMemory.Suggestions==6)
 for _,suggestion in ipairs(nativeMemory.Suggestions) do
  assert(#suggestion<=255 and suggestion~=event.Text and not suggestion:find("snapshot",1,true))
 end
 assert(Snapshot(nativeMemory)==Snapshot(CampfireTales.GetMemory(event,{},{})),"memory cache unstable")
end
-- Exercise the real editor path, not just the bridge detector.
local memories=CampfireTales.GetMemories(AutoBiographer_Controller:GetEvents(),{}, {})
assert(#memories>0)
local panel={SelectedMemory=memories[1],IsDirty=function() return false end,
 LoadDraft=function(self) self.DraftTitle,self.DraftText="","" end,SyncDraft=function() end}
local tale=AutoBiographer_StoryWeaver.Editor.Weave(panel)
assert(tale and panel.DraftTitle~="A recorded memory" and #panel.DraftText<=255)
local focused=false for _,entry in ipairs(tale.Arc.Entries) do if entry.Index==panel.SelectedMemory.EventIndex then focused=true end end
assert(focused,"editor lost selected fishing memory")
local native=CustomEvent.New(1796000000,nil,"I met an old friend in Goldshire.")
assert(Snapshot(CampfireTales.GetMemory(native,{},{}))==Snapshot(OriginalGetMemory(native,{},{})),"non-fishing memory changed")
local longDetail={id="long",category="bests",weight=21.26,fish=string.rep("魚",60),spot=string.rep("岸",60)}
local longEvent=CustomEvent.New(1796200000,nil,"old telemetry")
longEvent.ABFL={Version=1,ID=longDetail.id,Category=longDetail.category,Detail=longDetail}
local longMemory=CampfireTales.GetMemory(longEvent,{}, {})
assert(longMemory and #longMemory.Title<=60)
for _,suggestion in ipairs(longMemory.Suggestions) do assert(#suggestion<=255) end
local originalWeave=AutoBiographer_StoryWeaver.Weaver.Weave
AutoBiographer_StoryWeaver.Weaver.Weave=function() error("upstream update fixture") end
bridge.Stories.memoryCache={}
local fallback=CampfireTales.GetMemory(longEvent,{}, {})
assert(fallback and fallback.Title~="A recorded memory")
for _,suggestion in ipairs(fallback.Suggestions) do assert(#suggestion<=255 and not suggestion:find("telemetry",1,true)) end
AutoBiographer_StoryWeaver.Weaver.Weave=originalWeave
bridge.Stories.memoryCache={}
local events=AutoBiographer_Controller:GetEvents()
events[#events+1]=native
local owned, invariants=0,{}
for index,event in ipairs(events) do
 if event.ABFL then
  event.Text="Fishing Log: "..(event.ABFL.Detail.text or "old telemetry").." (updated saved snapshot)"
  owned=owned+1
 end
 invariants[index]=Snapshot({event.Timestamp,event.Coordinates,event.Type,event.SubType,event.ABFL and event.ABFL.ID})
end
local ledger,source=Snapshot(bridge.character.synced),Snapshot({TheFishingLogChar,TheFishingLogDB})
assert(writer:Rewrite()==owned,"rewrite did not cover bridge provenance")
assert(#events==owned+1 and writer:Rewrite()==0,"rewrite duplicated or changed entries twice")
for index,event in ipairs(events) do
 assert(invariants[index]==Snapshot({event.Timestamp,event.Coordinates,event.Type,event.SubType,event.ABFL and event.ABFL.ID}),"rewrite changed event identity")
 if event.ABFL then assert(not event.Text:find("snapshot",1,true) and not event.Text:find("Fishing Log:",1,true)) end
end
assert(native.Text=="I met an old friend in Goldshire.","rewrite touched another addon/user event")
assert(ledger==Snapshot(bridge.character.synced) and source==Snapshot({TheFishingLogChar,TheFishingLogDB}),"rewrite changed sync/source data")
assert(writer:Sync(false)==0,"rewrite broke deduplication")
SlashCmdList.ABFL("rewrite")
assert(messages[#messages]:find("/reload",1,true),"rewrite cache advice absent")
print("PASS: natural prose; thresholds and exceptions; six variants per type; native memories/editor; varied bounded tales; idempotent in-place rewrite")
print("Sample journal: "..text)
print("Sample woven tale: "..tale.Title.." | "..tale.Text)
''')

# Ensure every shipped Lua file is parsed by an actual Lua 5.1 compiler.
for file in base.rglob('*.lua'):
    lua.eval('function(s) assert(loadstring(s)) end')(file.read_text(encoding='utf-8-sig'))
print('PASS: all shipped Lua files compile under Lua 5.1')

saved = lua.eval('SaveLiteral({bridgeDB=AutoBiographer_FishingLogDB,character=TheFishingLogChar,account=TheFishingLogDB,events=AutoBiographer_Controller.CharacterData.Events})')
reloaded = LuaRuntime(unpack_returned_tuples=True)
reloaded.execute(PRELUDE)
for file in ['Enum.lua', 'Classes/Event.lua', 'Classes/CampfireTales.lua', 'Controller.lua']:
    load('AutoBiographer/' + file, runtime=reloaded)
for file in ['Core.lua', 'Compat.lua', 'Index.lua', 'Arcs.lua', 'Grammar.lua', 'Weaver.lua', 'Hooks.lua']:
    load('AutoBiographer_StoryWeaver/' + file, runtime=reloaded)
reloaded.execute('restored=' + saved)
reloaded.execute('''
AutoBiographer_FishingLogDB=restored.bridgeDB
TheFishingLogChar,TheFishingLogDB=restored.character,restored.account
TheFishingLog.cdb,TheFishingLog.db=TheFishingLogChar,TheFishingLogDB
AutoBiographer_Controller.CharacterData={Events=restored.events,Catalogs={}}
''')
ns2 = reloaded.table()
for file in ['Core/Init.lua', 'Core/Utils.lua', 'Modules/FishingLogHook.lua',
             'Modules/AutoBiographerHook.lua', 'Modules/StoryWeaverHook.lua', 'Core/Core.lua']:
    load('AutoBiographer_FishingLog/' + file, 'AutoBiographer_FishingLog', ns2, runtime=reloaded)
reloaded.globals().bridge = ns2
reloaded.execute('''
local count=#AutoBiographer_Controller.CharacterData.Events
frames[#frames]:callback("PLAYER_LOGIN")
for _,fn in ipairs(timers) do fn() end
assert(bridge.Writer:Sync(true)==0 and bridge.Writer:Sync(false)==0, "fresh-runtime reload duplicated entries")
assert(#AutoBiographer_Controller.CharacterData.Events==count)
local c={itemID=6291,name="Brilliant Smallfish",weight=20,at=1796300010,specimen=true,spot={key="a1",name="Mirror Lake"}}
TheFishingLog:Fire("TFL_CATCH",c)
assert(#AutoBiographer_Controller.CharacterData.Events==count+1, "live specimen missing after reload")
TheFishingLog:Fire("TFL_CATCH",c)
assert(#AutoBiographer_Controller.CharacterData.Events==count+1)
local source=Snapshot({TheFishingLogChar,TheFishingLogDB})
bridge.Writer:Sync(true)
assert(source==Snapshot({TheFishingLogChar,TheFishingLogDB}), "source data modified")
TheFishingLog.IsMe=nil
assert(pcall(bridge.Source.Collect,bridge.Source), "missing IsMe escaped guard")
TheFishingLog.On=nil
TheFishingLog.CheckSpotRecord=nil
assert(pcall(bridge.Source.OnInit,bridge.Source), "missing hook/API escaped guard")
AutoBiographer_StoryWeaver.Grammar=nil
assert(pcall(bridge.Stories.OnInit,bridge.Stories), "missing grammar escaped guard")
print("PASS: fresh-runtime SavedVariables reload; live specimens; immutable source; compatibility degradation")
''')
