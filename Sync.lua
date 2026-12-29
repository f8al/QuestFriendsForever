-- Copyright (C) 2026 Skip Cruse (f8al)
-- SPDX-License-Identifier: GPL-3.0-only

local _, Q = ...
local C, prefix = Q.identity, "QFF1"
local peers, incoming, units, queue = {}, {}, {}, {}
local version, last, force, dirty, worker = 0,nil,false,true,nil
Q.peers=peers
Q.units=units
Q.status="Reading quest data..."
local function roster()
    local fresh={}
    if not IsInRaid() then
        for i=1,4 do
            local unit="party"..i
            if UnitExists(unit) then
                local key=C.UnitFullName(unit)
                if key then fresh[key]=unit end
            end
        end
    end
    for key in pairs(units) do
        if not fresh[key] then peers[key],incoming[key]=nil,nil end
    end
    if Q.gear then
        for key in pairs(units) do if not fresh[key] then Q.gear.reset() break end end
        for key in pairs(fresh) do if not units[key] then Q.gear.reset() break end end
    end
    units=fresh
    Q.units=fresh
end

-- Delta coded IDs. No names, free text, or Polestar data records on the wire.
function Q.encode(state)
    local ids,out,prev={},{},0
    for id in pairs(state) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        out[#out+1]=state[id]..(id-prev)
        prev=id
    end
    return table.concat(out)
end
function Q.decode(s)
    local out,pos,id={},1,0
    while pos<=#s do
        local a,b,k,d=s:find("([ADP])(%d+)",pos)
        if a~=pos or #d>8 or tonumber(d)==0 then return end
        id=id+tonumber(d)
        if id>99999999 then return end
        out[id],pos=k,b+1
    end
    return out
end
local function publish()
    if not next(units) or not last then return end
    version=version+1
    local n=math.max(1,math.ceil(#last/210))
    queue={}
    for i=1,n do
        queue[i]=version..":"..i..":"..n..":"..last:sub((i-1)*210+1,i*210)
    end
    force=false
end
-- Counts travel separately so progress changes never require a full snapshot.
local counts, sent = {}, {}
Q.counts=counts
local localLog,objectiveHistory={},{}
function Q.objectiveCounts(value)
    if type(value)~="string" or #value>180 then return end
    local result={}
    local pos=1
    while pos<=#value do
        local first,last,done,total=value:find("(%d+)/(%d+)",pos)
        if first~=pos then return end
        done,total=tonumber(done),tonumber(total)
        if total>999999 or done>total then return end
        result[#result+1]={done,total}
        pos=last+1
        if pos<=#value then
            local nextCount=value:match("^,%s*()",pos)
            if not nextCount or nextCount>#value then return end
            pos=nextCount
        end
    end
    return result
end

local function checkObjectives(id)
    if QFFAlerts==false or not Q.mine or Q.mine[id]~="A" then
        objectiveHistory[id]=nil
        return
    end
    local localCounts=Q.objectiveCounts(localLog[id])
    if not localCounts or #localCounts==0 then
        objectiveHistory[id]=nil
        return
    end
    local names,values={}, {localCounts}
    for name in pairs(units) do
        local peer=peers[name]
        if not peer then return end
        if peer.state[id]=="A" then
            local progress=Q.objectiveCounts(counts[name] and counts[name][id])
            if not progress or #progress~=#localCounts then return end
            for i,line in ipairs(progress) do
                if line[2]~=localCounts[i][2] then return end
            end
            names[#names+1],values[#values+1]=name,progress
        end
    end
    if #names==0 then objectiveHistory[id]=nil return end
    table.sort(names)
    local totals={}
    for i,line in ipairs(localCounts) do totals[i]=line[2] end
    local signature=table.concat(names,"\n")..":"..table.concat(totals,",")
    local history=objectiveHistory[id]
    if not history or history.members~=signature then
        history={members=signature}
        objectiveHistory[id]=history
    end
    local completed={}
    for i,line in ipairs(localCounts) do
        local done=line[2]>0
        for _,progress in ipairs(values) do
            if progress[i][1]<line[2] then done=false break end
        end
        if done and history[i]==false then completed[#completed+1]=tostring(i) end
        history[i]=done or history[i]==true
    end
    if #completed>0 and DEFAULT_CHAT_FRAME then
        local title=Q.source and Q.source.GetQuestTitle(id) or ("Quest "..id)
        local label=#completed==1 and "objective " or "objectives "
        DEFAULT_CHAT_FRAME:AddMessage("QFF: "..title.." - "..label..table.concat(completed,", ")..
            " complete for all "..#values.." players on the quest.")
    end
end

function Q.setObjectiveAlerts(enabled)
    QFFAlerts=enabled
    objectiveHistory={}
    if enabled then
        for id in pairs(localLog) do checkObjectives(id) end
    end
end

local function progress()
    if not Q.source or Q.status or not next(units) then return end
    local log=Q.source.readLog()
    local previous=localLog
    localLog=log
    for id in pairs(objectiveHistory) do
        if not log[id] then objectiveHistory[id]=nil end
    end
    for id,value in pairs(log) do
        if value~=previous[id] then
            checkObjectives(id)
            Q.progressChanged=true
        end
    end
    for id in pairs(sent) do if not log[id] then sent[id]=nil end end
    for id,value in pairs(log) do
        if sent[id]~=value and #value<=180 then
            sent[id]=value
            return "C"..id..":"..value
        end
    end
end
local savePeers
local function receive(sender,msg)
    local key
    for name,unit in pairs(units) do
        if C.SenderIsUnit(sender,unit) or C.SenderName(sender)==name then key=name break end
    end
    if not key then return end
    if Q.gear and msg:sub(1,1)=="G" then Q.gear.receive(key,msg) return end
    local id,value=msg:match("^C(%d+):([%d/, ]*)$")
    if id then
        id=tonumber(id)
        if id>0 and id<100000000 and Q.objectiveCounts(value) then
            local t=counts[key] or {}
            if t[id] or (t.n or 0)<80 then
                if not t[id] then t.n=(t.n or 0)+1 end
                t[id]=value
                counts[key]=t
                checkObjectives(id)
                if peers[key] and peers[key].state[id]=="A" then Q.progressChanged=true end
            end
        end
        return
    end
    if msg=="?" then
        sent={}
        force=true
        return
    end
    local v,i,n,data=msg:match("^(%d+):(%d+):(%d+):([ADP%d]*)$")
    if not v then return end
    i,n=tonumber(i),tonumber(n)
    if i<1 or i>n or n>512 then return end
    local r=incoming[key]
    if not r or r.v~=v then
        r={v=v,n=n,count=0}
        incoming[key]=r
    end
    if r.n~=n or r[i] then return end
    r[i],r.count=data,r.count+1
    if r.count==n then
        incoming[key]=nil
        local state=Q.decode(table.concat(r,"",1,n))
        if state then
            for q in pairs(counts[key] or {}) do
                if q~="n" and state[q]~="A" then
                    counts[key][q]=nil
                    counts[key].n=counts[key].n-1
                end
            end
            peers[key]={name=key,state=state,stamp=time()}
            savePeers()
            for id in pairs(localLog) do checkObjectives(id) end
            Q.changed=true
        end
    end
end
savePeers=function()
    local save={}
    for key,p in pairs(peers) do save[key]=p end
    if next(save) then QFFSaved=save end
end

local function send(msg)
    if next(units) and not IsInRaid() then C_ChatInfo.SendAddonMessage(prefix,msg,"PARTY") end
end
function Q.refresh()
    roster()
    sent={}
    dirty,force=true,true
    send("?")
end
local events=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","GROUP_ROSTER_UPDATE","CHAT_MSG_ADDON","QUEST_LOG_UPDATE",
    "PLAYER_LEVEL_UP","QUEST_TURNED_IN","PLAYER_REGEN_ENABLED"}) do events:RegisterEvent(e) end
local ready=false
events:SetScript("OnEvent",function(_,e,a,b,c,d)
    if e=="PLAYER_LOGIN" then
        C_ChatInfo.RegisterAddonMessagePrefix(prefix)
        ready=true
        Q.refresh()
    elseif ready and e=="CHAT_MSG_ADDON" then
        if a==prefix and c=="PARTY" then receive(d,b) end
    elseif e=="GROUP_ROSTER_UPDATE" and ready then
        local old=units
        roster()
        for key in pairs(units) do if not old[key] then Q.refresh() break end end
        for key in pairs(counts) do if not units[key] then counts[key]=nil end end
        if not next(units) then queue={} end
        for key in pairs(old) do
            if not units[key] then objectiveHistory={} break end
        end
        for key in pairs(units) do
            if not old[key] then objectiveHistory={} break end
        end
        Q.changed=true
    else dirty=true end
end)
local nextScan,nextCounts=0,0
function Q.switch(name)
    QFFProvider=name
    localLog,objectiveHistory={},{}
    worker,last,queue,nextScan=nil,nil,{},0
    Q.mine,Q.source,Q.status,Q.changed=nil,nil,'Reading quest data...',true
    Q.refresh()
end
C_Timer.NewTicker(0.15,function()
    if not ready or InCombatLockdown() then return end
    if dirty and not worker and GetTime()>=nextScan then
        dirty=false
        nextScan=GetTime()+10
        worker=coroutine.create(function() return Q.scan(coroutine.yield) end)
    end
    if worker then
        for i=1,5 do
            local ok,state,err=coroutine.resume(worker)
            if coroutine.status(worker)=="dead" then
                worker=nil
                if ok and state then
                    Q.mine=state
                    Q.status=nil
                    for id in pairs(localLog) do checkObjectives(id) end
                    local encoded=Q.encode(state)
                    if last~=encoded then last,force=encoded,true end
                else
                    Q.status=err or tostring(state)
                    if not Q.source then dirty=true end
                end
                Q.changed=true
                break
            end
        end
    end
    if force and not worker and next(units) and #queue==0 then publish() end
    if #queue>0 then send(table.remove(queue,1))
    elseif Q.gear and Q.gear.request then Q.gear.request=false send("G?")
    elseif Q.gear and #Q.gear.queue>0 then send(table.remove(Q.gear.queue,1))
    elseif GetTime()>=nextCounts then
        local msg=progress()
        if msg then send(msg) else nextCounts=GetTime()+1 end
    end
end)
