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
for _,file in ipairs({"Planner","Sync","Panel"}) do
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
