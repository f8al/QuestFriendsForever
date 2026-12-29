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

local function worldPoint(map,x,y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D
        and type(map)=="number" and type(x)=="number" and type(y)=="number"
        and x>=0 and x<=1 and y>=0 and y<=1 and (x~=0 or y~=0)) then return end
    local continent,position=C_Map.GetWorldPosFromMapPos(map,CreateVector2D(x,y))
    if position then
        local wx,wy=position:GetXY()
        return continent,wx,wy
    end
end

function Q.playerPosition()
    if Q.source.name=="Polestar" and Polestar and Polestar.Compat.GetPlayerWorldPosition then
        local continent,x,y=Polestar.Compat.GetPlayerWorldPosition()
        if continent then return continent,x,y end
    end
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local map=C_Map.GetBestMapForUnit("player")
    local position=map and C_Map.GetPlayerMapPosition(map,"player")
    if position then return worldPoint(map,position:GetXY()) end
end

local function rewardXP(id,active)
    if active and GetQuestLogRewardXP then
        local ok,xp=pcall(GetQuestLogRewardXP,id)
        if ok and type(xp)=="number" and xp>0 then return xp end
    end
end

local function polestarPoints(db,refs,visit)
    local convert=Polestar.Compat.MapToWorld
    if not (refs and db.EachSpawn and convert) then return end
    local function spawn(_,_,map,frame,x,y)
        visit(convert(map,x,y,frame))
    end
    for _,id in ipairs(refs.npc or {}) do db.EachSpawn(id,spawn) end
    for _,id in ipairs(refs.object or {}) do db.EachSpawn(-id,spawn) end
end

local function questie()
    if not Questie or not QuestieLoader then return nil,"Enable Questie with QuestieDB, or enable Polestar." end
    if not Questie.API or not Questie.API.isReady then return nil,"Waiting for Questie initialization..." end
    if adapter and loader==QuestieLoader then return adapter end
    local db=QuestieLoader:ImportModule("QuestieDB")
    if not (db and db.IsDoable and db.QueryQuestSingle and db.QuestPointers and next(db.QuestPointers)) then
        return nil,"Questie database unavailable. Check Questie and QuestieDB versions."
    end
    local function optionalModule(name)
        local ok,module=pcall(QuestieLoader.ImportModule,QuestieLoader,name)
        if ok then return module end
    end
    local maps,xp=optionalModule("ZoneDB"),optionalModule("QuestXP")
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
        local pre=get(id,"preQuestSingle")
        local preAll,strict={},{}
        if not pre then
            for _,required in ipairs(get(id,"preQuestGroup") or {}) do
                if required<0 then strict[#strict+1]=-required
                else preAll[#preAll+1]=required end
            end
        end
        return {title=title(id),zone=zone,pre=pre,preAll=preAll,preStrict=strict,
            groupAlternatives=true,excl=get(id,"exclusiveTo"),
            start=get(id,"startedBy"),finish=get(id,"finishedBy"),
            dungeon=dungeon and (area(zone) or "Dungeon quests") or nil}
    end
    local function points(refs,visit)
        if not (refs and maps and maps.GetUiMapIdByAreaId) then return end
        for kind,query in pairs({db.QueryNPCSingle,db.QueryObjectSingle}) do
            for _,id in ipairs(refs[kind] or {}) do
                for areaId,spawns in pairs(query(id,"spawns") or {}) do
                    local map=maps:GetUiMapIdByAreaId(areaId)
                    for _,point in ipairs(spawns) do
                        if type(point[1])=="number" and type(point[2])=="number" then
                            visit(worldPoint(map,point[1]/100,point[2]/100))
                        end
                    end
                end
            end
        end
    end
    local function questXP(id,active)
        local actual=rewardXP(id,active)
        if actual then return actual end
        if xp and xp.db and xp.db[id] and xp.GetQuestLogRewardXP then
            local ok,reward=pcall(xp.GetQuestLogRewardXP,xp,id)
            if ok and type(reward)=="number" and reward>=0 then return reward end
        end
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
    adapter={name="Questie",scan=scan,readLog=readLog,GetQuest=record,GetQuestTitle=title,MapName=area,VisitPoints=points,RewardXP=questXP}
    return adapter
end

function Q.scan(pause)
    local p=Polestar
    local db=p and p.QuestDB
    local source,reason
    if QFFProvider~="questie" and db and p.Party and db.Load() then
        source={name="Polestar",scan=Q.polestarScan,readLog=p.Party.ReadLog,
            GetQuest=db.GetQuest,GetQuestTitle=db.GetQuestTitle,MapName=p.Compat.MapName,
            VisitPoints=function(refs,visit) polestarPoints(db,refs,visit) end,RewardXP=rewardXP}
    elseif QFFProvider~="polestar" then source,reason=questie() end
    if not source then return nil,reason or "Enable Polestar QuestDB or use /qff auto." end
    Q.source=source
    return source.scan(pause)
end
