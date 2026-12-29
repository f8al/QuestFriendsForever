-- Copyright (C) 2026 Skip Cruse (f8al)
-- SPDX-License-Identifier: GPL-3.0-only

local _, Q = ...
local loader, adapter
local function playerKey(unit)
    local name,second=UnitName(unit)
    if not name then return end
    local c=Constants and Constants.CharacterNameSeparatorConsts
    local sep=c and c.CHARACTERNAME_SURNAME_SEPARATOR or " "
    if second and second~="" and not name:find(sep,1,true) then
        return name..sep..second
    end
    return name
end
local function senderName(s)
    return s:match("^[^%-]+")
end
Q.identity=Polestar and Polestar.Compat or {
    UnitFullName=playerKey, SenderName=senderName,
    SenderIsUnit=function(sender,unit)
        local ok,same=pcall(UnitIsUnit,sender,unit)
        return ok and same
    end
}

local function readLog()
    local log={}
    for i=1,C_QuestLog.GetNumQuestLogEntries() do
        local info=C_QuestLog.GetInfo(i)
        if info and not info.isHeader and not info.isHidden and info.questID and info.questID>0 then
            local counts={}
            for j,o in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                local total=o.numRequired or 1
                counts[j]=(o.finished and total or o.numFulfilled or 0).."/"..total
            end
            log[info.questID]=table.concat(counts,", ")
        end
    end
    return log
end

local function questie()
    if not Questie or not QuestieLoader then return nil,"Enable Questie with QuestieDB, or enable Polestar." end
    if not Questie.API or not Questie.API.isReady then return nil,"Waiting for Questie initialization..." end
    if adapter and loader==QuestieLoader then return adapter end
    local db=QuestieLoader:ImportModule("QuestieDB")
    if not (db and db.IsDoable and db.QueryQuestSingle and db.QuestPointers and next(db.QuestPointers)) then
        return nil,"Questie database unavailable. Check Questie and QuestieDB versions."
    end
    local get=db.QueryQuestSingle
    local ids={}
    for id in pairs(db.QuestPointers) do
        if type(id)=="number" and id>0 then ids[#ids+1]=id end
    end
    table.sort(ids)
    local function title(id)
        if db.QuestPointers[id] then return get(id,"name") end
    end
    local function area(id)
        if id and id>0 then return C_Map.GetAreaInfo(id) end
    end
    local function record(id)
        if not db.QuestPointers[id] then return end
        local zone=get(id,"zoneOrSort")
        local dungeon=db.IsDungeonQuest and db.IsDungeonQuest(id)
        return {title=title(id),zone=zone,pre=get(id,"preQuestSingle"),preAll=get(id,"preQuestGroup"),
            dungeon=dungeon and (area(zone) or "Dungeon quests") or nil}
    end
    local function scan(pause)
        local state,log={},readLog()
        local level=UnitLevel("player")
        local grey=GetQuestGreenRange and level-GetQuestGreenRange() or 0
        for i,id in ipairs(ids) do
            if pause and i%120==0 then pause() end
            if log[id]~=nil or (C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id)) then state[id]="A"
            elseif C_QuestLog.IsQuestFlaggedCompleted(id) then state[id]="D"
            else
                local l=get(id,"questLevel") or 0
                if (l<=0 or (l>grey and l<=level+3)) and (get(id,"requiredLevel") or 0)<=level
                    and db.IsDoable(id) then state[id]="P" end
            end
        end
        for id in pairs(log) do state[id]="A" end
        return state
    end
    loader=QuestieLoader
    adapter={name="Questie",scan=scan,readLog=readLog,GetQuest=record,GetQuestTitle=title,MapName=area}
    return adapter
end

function Q.scan(pause)
    local p=Polestar
    local db=p and p.QuestDB
    local source,reason
    if QFFProvider~="questie" and db and p.Party and db.Load() then
        source={name="Polestar",scan=Q.polestarScan,readLog=p.Party.ReadLog,
            GetQuest=db.GetQuest,GetQuestTitle=db.GetQuestTitle,MapName=p.Compat.MapName}
    elseif QFFProvider~="polestar" then source,reason=questie() end
    if not source then return nil,reason or "Enable Polestar QuestDB or use /qff auto." end
    Q.source=source
    return source.scan(pause)
end
