-- Copyright (C) 2026 Skip Cruse (f8al)
-- SPDX-License-Identifier: GPL-3.0-only

local _, Q = ...
local P = Polestar

-- Only retain decisions. Polestar owns quest records and requirement rules.
function Q.polestarScan(pause)
    local DB,C=P.QuestDB,P.Compat
    if not DB or not DB.Load() or not C_QuestLog or not C_QuestLog.IsQuestFlaggedCompleted then
        return nil, "Enable Polestar QuestDB and its data pack, then reload."
    end
    local log, ctx = P.Party.ReadLog(), DB.PlayerContext()
    local state, opts = {}, {levelAbove=3}
    local function done(id) return C.IsQuestCompleted(id) end
    local function active(id) return log[id] ~= nil or C.IsOnQuest(id) end
    for i,id in ipairs(DB.QuestIds()) do
        if pause and i%120==0 then pause() end
        if active(id) then state[id]="A"
        elseif done(id) then state[id]="D"
        elseif DB.CheckAvailable(id,ctx,done,active,opts) then
            local q=DB.GetQuest(id)
            if not q.skill and not q.holiday and
                (#q.start.npc+#q.start.object+#q.start.item)>0 then state[id]="P" end
        end
    end
    for id in pairs(log) do state[id]="A" end
    return state
end

local function playable(s) return s=="A" or s=="P" end
local function add(groups,key,item)
    if not groups[key] then groups[key]={name=key,rows={},score=0} end
    local g=groups[key]
    g.rows[#g.rows+1]=item
    g.score=g.score+item.score
end
local function ranked(groups)
    local list={}
    for _,g in pairs(groups) do
        table.sort(g.rows,function(a,b)
            if a.score~=b.score then return a.score>b.score end
            return a.id<b.id
        end)
        list[#list+1]=g
    end
    table.sort(list,function(a,b)
        if a.score~=b.score then return a.score>b.score end
        return a.name<b.name
    end)
    return list
end

function Q.plan(team,dungeons)
    local DB,C=Q.source,Q.source
    local zones, runs, chains, solo, party = {},{},{},{},{}
    local seen={}
    for _,p in ipairs(team) do
        for id,s in pairs(p.state) do
            if playable(s) then seen[id]=true end
        end
    end
    for id in pairs(seen) do
        local q=DB.GetQuest(id)
        local title=q and q.title or C.GetQuestTitle(id) or ("Quest "..id)
        local all,active,othersDone=true,0,true
        local labels={}
        for i,p in ipairs(team) do
            local s=p.state[id]
            if not playable(s) then all=false end
            if i>1 and s~="D" then othersDone=false end
            if s=="A" then active=active+1 end
            labels[i]=p.name.." "..(({P="pickup",A="active",D="done"})[s] or "?")
        end
        local row={id=id,title=title,detail=table.concat(labels,"   "),score=2+active}
        local zone=q and q.zone and C.MapName(q.zone) or "Unmapped"
        if active>0 then add(party,"Active quests",row) end
        if all then
            local run=dungeons[id] or (q and q.dungeon)
            if run then add(runs,run,row)
            else add(zones,zone,row) end
        elseif othersDone and #team>1 and playable(team[1].state[id]) then
            add(solo,zone,row)
        end
        -- Surface possible catch up steps without assuming the whole chain unlocks.
        if q and not all then
            for _,list in ipairs({q.preAll or {},q.pre or {}}) do
                for _,pre in ipairs(list) do
                    local need,ok={},true
                    for _,p in ipairs(team) do
                        if not playable(p.state[id]) then
                            if p.state[id]=="D" or not playable(p.state[pre]) then ok=false end
                            need[#need+1]=p.name
                        end
                    end
                    if ok and #need<#team then
                        add(chains,title,{id=pre,title=DB.GetQuestTitle(pre) or tostring(pre),
                            detail=table.concat(need,", ").." first   /   check remaining requirements",score=1})
                    end
                end
            end
        end
    end
    return {Zones=ranked(zones),Dungeons=ranked(runs),Chains=ranked(chains),
        Solo=ranked(solo),Party=ranked(party)}
end
