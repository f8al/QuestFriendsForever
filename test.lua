-- Copyright (C) 2026 Skip Cruse (f8al)
-- SPDX-License-Identifier: GPL-3.0-only

-- Run with Lua 5.1 from the repository root.
local Q,events,timers={}, {}, {}
local function noop() end
local db,compat={},{}
Polestar={QuestDB=db,Compat=compat,Party={ReadLog=function() return {[1]="2/5"} end,
    Members=function() return {} end}}
local records={
    {title="Shared",zone=10,pre={}},
    {title="First step",zone=10},
    {title="Next step",zone=10,pre={2}},
    {title="Dungeon",zone=20},
    {title="Unknown",zone=20}
}
function db.GetQuest(i) return records[i] end
function db.GetQuestTitle(i) return records[i].title end
function db.QuestIds() return {1,2,3,4,5} end
function db.PlayerContext() return {} end
function db.Load() return true end
function db.CheckAvailable(i) return i==3 or i==4 end
for _,q in ipairs(records) do q.start={npc={1},object={},item={}} end
function compat.MapName(i) return "Zone "..i end
function compat.IsQuestCompleted(i) return i==2 end
function compat.IsOnQuest() return false end
function compat.UnitFullName() return "Friend" end
function compat.SenderIsUnit(s) return s=="Friend" end
function compat.SenderName(s) return s end
C_QuestLog={IsQuestFlaggedCompleted=compat.IsQuestCompleted}
local widget={}
setmetatable(widget,{__index=function() return noop end})
function widget:CreateFontString() return self end
function widget:IsShown() return true end
function widget:SetScript(k,v) events[k]=v end
function CreateFrame() return widget end
C_Timer={NewTicker=function(_,fn) table.insert(timers,fn) end}
C_ChatInfo={RegisterAddonMessagePrefix=noop,SendAddonMessage=noop}
function UnitExists(s) return s=="party1" end
IsInRaid,InCombatLockdown=noop,noop
GetTime,time=os.time,os.time
UISpecialFrames,SlashCmdList={},{}
for _,file in ipairs({"Providers","Planner","Gear","Sync","Panel"}) do
    assert(loadfile(file..".lua"))("QuestFriendsForever",Q)
end
events.OnEvent(nil,"PLAYER_LOGIN")
timers[1]()
assert(Q.mine and Q.mine[1]=="A" and Q.mine[2]=="D" and Q.mine[3]=="P")
local peer={[1]="P",[2]="A",[4]="A",[5]="D"}
local encoded=Q.encode(peer)
assert(Q.encode(Q.decode(encoded))==encoded)
assert(not Q.decode("A0") and not Q.decode("P1!"))
local function receive(who,s) events.OnEvent(nil,"CHAT_MSG_ADDON","QFF1",s,"PARTY",who) end
receive("Other","1:1:1:"..encoded)
assert(not next(Q.peers))
receive("Friend","1:2:2:"..encoded:sub(4))
assert(not next(Q.peers))
receive("Friend","1:1:2:"..encoded:sub(1,3))
assert(QFFSaved.Friend.state[4]=="A")
SlashCmdList.QUESTFRIENDSFOREVER("open")
Q.mine[5]="P"
local p=Q.plan({{name="Me",state=Q.mine},Q.peers.Friend},{[4]="Caverns"})
assert(#p.Zones==1 and #p.Zones[1].rows==1 and p.Zones[1].rows[1].id==1)
assert(p.Dungeons[1].name=="Caverns")
assert(p.Chains[1].rows[1].id==2)
assert(p.Solo[1].rows[1].id==5)
assert(#p.Party[1].rows==3)
UnitExists=noop
events.OnEvent(nil,"GROUP_ROSTER_UPDATE")
assert(not next(Q.peers) and QFFSaved.Friend)
print("PASS: scan, sync, roster, saved party, dashboard, zones, dungeons, chains, solo and party")

-- A clean Questie only client exchanges snapshots with the Polestar fixture.
local data={
    [1]={name="Shared",zoneOrSort=10,questLevel=42},
    [2]={name="First",zoneOrSort=10,questLevel=40},
    [3]={name="Next",zoneOrSort=10,preQuestSingle={2},questLevel=43},
    [4]={name="Dungeon",zoneOrSort=20,questLevel=42},
    [5]={name="Locked",zoneOrSort=10,requiredLevel=50},
    [6]={name="Hidden",zoneOrSort=10}
}
local qdb={QuestPointers=data,QueryQuestSingle=function(i,k) return data[i][k] end,
    IsDoable=function(i) return i~=6 end,IsDungeonQuest=function(i) return i==4 end}
Questie={API={isReady=false}}
QuestieLoader={ImportModule=function(_,name) assert(name=="QuestieDB") return qdb end}
C_Map={GetAreaInfo=function(id) return "Area "..id end}
function UnitLevel() return 42 end
function UnitName() return "Friend","Tester" end
C_QuestLog.GetNumQuestLogEntries=function() return 1 end
C_QuestLog.GetInfo=function() return {questID=1} end
C_QuestLog.GetQuestObjectives=function() return {{numRequired=5,numFulfilled=4}} end
local other={}
local saved=Polestar
Polestar=nil
for _,file in ipairs({"Providers","Planner","Gear","Sync","Panel"}) do
    assert(loadfile(file..".lua"))("QFF",other)
end
assert(not other.scan())
Questie.API.isReady=true
UnitExists=function(u) return u=="party1" end
events.OnEvent(nil,"PLAYER_LOGIN")
timers[3]()
assert(other.source.name=="Questie" and other.source.readLog()[1]=="4/5")
assert(other.mine[1]=="A" and other.mine[2]=="D" and other.mine[3]=="P")
assert(not other.mine[5] and not other.mine[6])
receive("Friend Tester","1:1:1:"..Q.encode(Q.mine))
receive("Friend Tester","C1:2/5")
assert(other.counts["Friend Tester"][1]=="2/5")
local mixed=other.plan({{name="Me",state=other.mine},other.peers["Friend Tester"]},{})
assert(mixed.Zones[1].name=="Area 10" and mixed.Dungeons[1].name=="Area 20")
SlashCmdList.QUESTFRIENDSFOREVER("open")
Polestar=saved
Q.switch("questie")
assert(Q.scan() and Q.source.name=="Questie")
Q.switch("auto")
assert(Q.scan() and Q.source.name=="Polestar")
print("PASS: Questie readiness, Questie only client, eligibility, mixed party, counts, switching")

local ranked=Q.gear.rank({
    {name="One",items={[1]="A",[2]="B",[3]="C"}},
    {name="Both",items={[4]="D",[5]="E"}},
    {name="Contested",items={[4]="D",[6]="F"}}
},{Me={[1]="A",[2]="A",[3]="A",[4]="A",[6]="A"},Friend={[5]="P",[6]="A"}})
assert(ranked[1].name=="Both" and ranked[2].contested==1 and ranked[3].people==1)
local g=other.gear
Polestar.Dungeons={Load=function() return true end,List=function() return {{key="run",name="Caverns"}} end,
    Bosses=function() return {{name="Boss",loot={10,20}}} end}
Polestar.Gear={CanScore=function() return true end,CompareToEquipped=function() return {minLevel=1} end,
    IsUpgrade=function(link) return link=="item:10" end,FillsEmptySlot=function() return false end}
Polestar.Compat.GetItemName=tostring
SlashCmdList.QUESTFRIENDSFOREVER("want 20")
assert(g.queue[1]:match("A10P10$"))
Q.gear.receive("Friend",g.queue[1])
assert(Q.gear.peers.Friend[10]=="A" and Q.gear.peers.Friend[20]=="P")
g.receive("Friend","G3:2:2:P3")
assert(not g.peers.Friend)
g.receive("Friend","G3:1:2:A1")
assert(g.peers.Friend[4]=="P")
UnitExists=noop
events.OnEvent(nil,"GROUP_ROSTER_UPDATE")
assert(not g.active and not next(g.peers))
print("PASS: Gear ranking, loot competition, wishlist, scoring, packet assembly and roster reset")

-- Route estimates use one continent, preserve pickup-before-turn-in, and
-- report XP coverage when a provider cannot price every quest.
local previousSource,previousPosition=Q.source,Q.playerPosition
local plannerRecords={
    [11]={title="Far",zone=10,finish={{1,700,0}}},
    [12]={title="Near",zone=10,start={{1,140,0}},finish={{1,70,0}}},
    [13]={title="Other continent",zone=10,finish={{2,7,0}}},
    [14]={title="Needs a pickup marker",zone=10,finish={{1,10,0}}},
    [21]={title="Start",zone=10},
    [22]={title="Middle",zone=10,pre={21}},
    [23]={title="Other requirement",zone=10},
    [24]={title="Unknown alternative",zone=10},
    [25]={title="Shared target",zone=10,preAll={22},pre={23,24}},
    [26]={title="Cyclic target",zone=10,pre={27}},
    [27]={title="Cycle",zone=10,pre={26}},
    [28]={title="Excluded target",zone=10,pre={21},excl={29}},
    [29]={title="Completed exclusive",zone=10},
}
Q.source={
    GetQuest=function(id) return plannerRecords[id] end,
    GetQuestTitle=function(id) return plannerRecords[id] and plannerRecords[id].title end,
    MapName=function() return "Test zone" end,
    VisitPoints=function(refs,visit)
        for _,point in ipairs(refs or {}) do visit(unpack(point)) end
    end,
    RewardXP=function(id,active)
        if id==11 then assert(active) return 1200 end
    end,
}
Q.playerPosition=function() return 1,0,0 end
local planningTeam={
    {name="Me",state={[11]="A",[12]="P",[13]="A",[14]="P",[25]="P",[26]="P",[28]="P"}},
    {name="Friend",state={[11]="A",[12]="P",[13]="A",[14]="P",[21]="A",[23]="P",[29]="D"}},
}
local plan=Q.plan(planningTeam,{})
local route=assert(plan.Zones[1].route)
assert(#route.rows==2 and route.rows[1].id==12 and route.rows[2].id==11)
assert(route.yards==840 and route.baseline==1330 and route.savedMinutes>0)
assert(route.xpCount==1 and route.xp==1200 and route.xpPerHour==7200)
assert(#plan.Chains==1 and #plan.Chains[1].rows==3)
for i,id in ipairs({21,22,23}) do assert(plan.Chains[1].rows[i].id==id) end

planningTeam[2].state[21]="D"
planningTeam[2].state[24]="D"
plan=Q.plan(planningTeam,{})
assert(#plan.Chains[1].rows==1 and plan.Chains[1].rows[1].id==22)
Q.playerPosition=function() end
assert(not Q.plan(planningTeam,{}).Zones[1].route)
Q.source,Q.playerPosition=previousSource,previousPosition
print("PASS: travel order and savings, partial XP, chain dependencies, alternatives, cycles and exclusives")

-- Exercise alerts through the addon message and local polling entry points.
local alerts,notices={},{}
local progressLog={[1]="0/5, 1/1"}
local now=100
local inParty=true
GetTime=function() return now end
UnitExists=function(unit) return inParty and unit=="party1" end
DEFAULT_CHAT_FRAME={AddMessage=function(_,text) notices[#notices+1]=text end}
alerts.identity=compat
local alertSource={GetQuestTitle=db.GetQuestTitle,readLog=function() return progressLog end}
function alerts.scan()
    alerts.source=alertSource
    return {[1]="A"}
end
assert(loadfile("Sync.lua"))("QuestFriendsForever",alerts)
local tick=timers[#timers]
local event=events.OnEvent
local function poll()
    now=now+2
    tick()
end
local function packet(message,sender)
    event(nil,"CHAT_MSG_ADDON","QFF1",message,"PARTY",sender or "Friend")
end
event(nil,"PLAYER_LOGIN")
poll()
poll()
packet("1:1:1:A1")
packet("C1:5/5, 1/1","Other")
packet("C1:1/5, 1/1")
assert(#notices==0)
progressLog={[1]="5/5, 1/1"}
poll()
assert(#notices==0)
packet("C1:6/5, 1/1")
packet("C1:6/6, 1/1")
assert(#notices==0)
packet("C1:5/5, 1/1")
assert(#notices==1 and notices[1]:find("objective 1 complete",1,true))
packet("C1:4/5, 1/1")
packet("C1:5/5, 1/1")
assert(#notices==1)

inParty=false
event(nil,"GROUP_ROSTER_UPDATE")
inParty=true
event(nil,"GROUP_ROSTER_UPDATE")
packet("2:1:1:A1")
packet("C1:5/5, 1/1")
assert(#notices==1)
alerts.setObjectiveAlerts(false)
packet("C1:5/5, 0/1")
packet("C1:5/5, 1/1")
assert(#notices==1)
alerts.setObjectiveAlerts(true)
assert(#notices==1)
assert(#alerts.objectiveCounts("0/0, 1/1")==2)
assert(not alerts.objectiveCounts("0/5,") and not alerts.objectiveCounts("10/5"))
print("PASS: shared objective transition, first sync, duplicates, mismatched counts and opt-out")

-- Dungeon preparation includes catch-up quests without widening Dashboard recommendations.
local prep=Q.plan({
    {name="You",state={[2]="D",[3]="P",[4]="P"}},
    {name="Friend",state={[2]="A",[4]="A"}},
    {name="Veteran",state={[3]="D",[4]="P"}},
},{[3]="Caverns",[4]="Caverns"})
assert(#prep.Dungeons[1].rows==1 and prep.Dungeons[1].rows[1].id==4)
assert(#prep.DungeonPrep[1].rows==2 and prep.DungeonPrep[1].rows[2].id==3)
local catchUpPath=assert(prep.DungeonPrep[1].rows[2].catchUp[1])
assert(catchUpPath.name=="Friend" and catchUpPath.steps[1]==2)
print("PASS: dungeon preparation includes partial-party quests and catch-up paths")

local playedPath,playedChannel
PlaySoundFile=function(path,channel)
    playedPath,playedChannel=path,channel
    return true
end
SlashCmdList.QUESTFRIENDSFOREVER(" ring ")
assert(playedPath=="Interface\\AddOns\\QuestFriendsForever\\QuestFriendsForever.mp3")
assert(playedChannel=="SFX")
print("PASS: /qff ring plays the bundled audio on the sound effects channel")

local noticeCount=#notices
SlashCmdList.QUESTFRIENDSFOREVER(" HELP ")
assert(#notices==noticeCount+4)
assert(notices[noticeCount+3]:find("/qff ring",1,true))
print("PASS: /qff help lists the available commands")
