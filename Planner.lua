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

-- Find a possible path from the current snapshot. An unknown quest can be
-- inferred only when it has explicit prerequisites that we can account for.
local function catchUp(target,state,quest)
    local visiting,remaining={},150
    local function ordered(ids)
        local list={}
        for _,id in ipairs(ids or {}) do
            if type(id)=="number" and id>0 then list[#list+1]=id end
        end
        table.sort(list)
        return list
    end
    local function blocked(q,completed)
        for _,id in ipairs(ordered(q.excl)) do
            if completed[id] or state[id]=="D" or state[id]=="A" then return true end
        end
    end
    local solve,choose
    function choose(ids,steps,completed,depth)
        local bestSteps,bestCompleted
        for _,id in ipairs(ids) do
            if completed[id] or state[id]=="D" then return steps,completed end
        end
        for _,id in ipairs(ids) do
            local trial,done={},{}
            for i,idDone in ipairs(steps) do trial[i],done[idDone]=idDone,true end
            if solve(id,trial,done,depth) and (not bestSteps or #trial<#bestSteps) then
                bestSteps,bestCompleted=trial,done
            end
        end
        return bestSteps,bestCompleted
    end
    local function requirements(q,steps,completed,depth)
        if blocked(q,completed) then return end
        local required,any,strict=ordered(q.preAll),ordered(q.pre),ordered(q.preStrict)
        if #required+#any+#strict==0 then return end
        for _,pre in ipairs(strict) do
            if not solve(pre,steps,completed,depth+1) then return end
        end
        for _,pre in ipairs(required) do
            if q.groupAlternatives then
                local alternatives={pre}
                local prerequisite=quest(pre)
                for _,other in ipairs(ordered(prerequisite and prerequisite.excl)) do
                    alternatives[#alternatives+1]=other
                end
                local branch,done=choose(alternatives,steps,completed,depth+1)
                if not branch then return end
                for i=#steps+1,#branch do steps[i],completed[branch[i]]=branch[i],true end
            elseif not solve(pre,steps,completed,depth+1) then return end
        end
        if #any>0 then
            local branch=choose(any,steps,completed,depth+1)
            if not branch then return end
            for i=#steps+1,#branch do steps[i],completed[branch[i]]=branch[i],true end
        end
        return not blocked(q,completed)
    end
    function solve(id,steps,completed,depth)
        if completed[id] or state[id]=="D" then return true end
        remaining=remaining-1
        if visiting[id] or depth>20 or remaining<0 then return false end
        local q=quest(id)
        visiting[id]=true
        local ok=playable(state[id]) or (q and requirements(q,steps,completed,depth))
        visiting[id]=nil
        if not ok or (q and blocked(q,completed)) then return false end
        for _,step in ipairs(steps) do
            local prior=quest(step)
            for _,other in ipairs(ordered(prior and prior.excl)) do
                if other==id then return false end
            end
        end
        steps[#steps+1],completed[id]=id,true
        return true
    end
    local q=quest(target)
    local steps={}
    if not q or state[target]=="D" then return end
    visiting[target]=true
    if requirements(q,steps,{},0) and #steps>0 then return steps end
end

-- A route prices pickup and turn-in markers, with a fixed allowance for
-- objectives. Compare the same stops in recommendation and nearest order.
local ROUTE_LIMIT,WALK_YARDS_PER_SECOND,QUEST_MINUTES=12,7,4
local function estimateRoute(group,team,source,quest,continent,x,y)
    if not (source.VisitPoints and type(continent)=="number"
        and type(x)=="number" and type(y)=="number") then return end
    local function locations(refs)
        local points={}
        source.VisitPoints(refs,function(map,wx,wy)
            if map==continent and type(wx)=="number" and type(wy)=="number"
                and math.abs(wx)<math.huge and math.abs(wy)<math.huge then
                points[#points+1]={x=wx,y=wy}
            end
        end)
        return points
    end
    local function nearest(points,fromX,fromY)
        local best,distance
        for _,point in ipairs(points) do
            local d=(point.x-fromX)^2+(point.y-fromY)^2
            if not distance or d<distance or (d==distance and
                (point.x<best.x or (point.x==best.x and point.y<best.y))) then
                best,distance=point,d
            end
        end
        if best then return best,math.sqrt(distance) end
    end
    local function leg(task,fromX,fromY)
        local pickup,walk=nearest(task.pickup,fromX,fromY)
        if pickup then fromX,fromY=pickup.x,pickup.y end
        local finish,distance=nearest(task.finish,fromX,fromY)
        return finish,(walk or 0)+distance
    end

    local tasks={}
    for _,row in ipairs(group.rows) do
        if #tasks==ROUTE_LIMIT then break end
        local q=quest(row.id)
        if q then
            local needsPickup=false
            for _,p in ipairs(team) do
                if p.state[row.id]=="P" then needsPickup=true break end
            end
            local finish=locations(q.finish)
            local pickup=needsPickup and locations(q.start) or {}
            if #finish>0 and (not needsPickup or #pickup>0) then
                tasks[#tasks+1]={row=row,pickup=pickup,finish=finish}
            end
        end
    end
    if #tasks==0 then return end
    local route={rows={},yards=0,baseline=0,xp=0,xpCount=0}
    local baselineRows={}
    local fromX,fromY=x,y
    for _,task in ipairs(tasks) do
        local finish,distance=leg(task,fromX,fromY)
        baselineRows[#baselineRows+1]=task.row
        route.baseline=route.baseline+distance
        fromX,fromY=finish.x,finish.y
    end

    fromX,fromY=x,y
    while #tasks>0 do
        local index,finish,distance
        for i,task in ipairs(tasks) do
            local point,walk=leg(task,fromX,fromY)
            if not distance or walk<distance then index,finish,distance=i,point,walk end
        end
        local task=table.remove(tasks,index)
        route.rows[#route.rows+1]=task.row
        route.yards=route.yards+distance
        fromX,fromY=finish.x,finish.y
        local xp=source.RewardXP and source.RewardXP(task.row.id,team[1].state[task.row.id]=="A")
        if xp then route.xp,route.xpCount=route.xp+xp,route.xpCount+1 end
    end
    if route.yards>route.baseline then
        route.rows=baselineRows
        route.yards=route.baseline
    end
    route.travelMinutes=route.yards/(WALK_YARDS_PER_SECOND*60)
    route.savedMinutes=(route.baseline-route.yards)/(WALK_YARDS_PER_SECOND*60)
    route.minutes=route.travelMinutes+#route.rows*QUEST_MINUTES
    if route.xpCount>0 then route.xpPerHour=route.xp*60/route.minutes end
    return route
end

function Q.plan(team,dungeons)
    local source=Q.source
    local records={}
    local function quest(id)
        if records[id]==nil then records[id]=source.GetQuest(id) or false end
        return records[id]
    end
    local zones, runs, chains, solo, party, preparation = {},{},{},{},{},{}
    local seen={}
    for _,p in ipairs(team) do
        for id,s in pairs(p.state) do
            if playable(s) then seen[id]=true end
        end
    end
    for id in pairs(seen) do
        local q=quest(id)
        local title=q and q.title or source.GetQuestTitle(id) or ("Quest "..id)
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
        local zone=q and q.zone and source.MapName(q.zone) or "Unmapped"
        if active>0 then add(party,"Active quests",row) end
        local run=dungeons[id] or (q and q.dungeon)
        if run then add(preparation,run,row) end
        if all then
            if run then add(runs,run,row)
            else add(zones,zone,row) end
        elseif othersDone and #team>1 and playable(team[1].state[id]) then
            add(solo,zone,row)
        end
        if q and not all then
            local ready,unresolved,paths=0,0,{}
            for _,p in ipairs(team) do
                if playable(p.state[id]) then
                    ready=ready+1
                else
                    local steps=catchUp(id,p.state,quest)
                    if steps then paths[#paths+1]={name=p.name,steps=steps}
                    else unresolved=unresolved+1 end
                end
            end
            if #paths>0 then
                local group={name=title.." (#"..id..")",rows={},unresolved=unresolved,stepCount=0}
                row.catchUp=paths
                for _,path in ipairs(paths) do
                    group.stepCount=group.stepCount+#path.steps
                    for i,step in ipairs(path.steps) do
                        local name=source.GetQuestTitle(step) or ("Quest "..step)
                        group.rows[#group.rows+1]={id=step,title=name,
                            detail=path.name.."   /   Step "..i.." of "..#path.steps,
                            score=-#group.rows}
                    end
                end
                group.score=1000*#paths+100*ready-group.stepCount-1000*unresolved
                chains[id]=group
            end
        end
    end
    local rankedZones=ranked(zones)
    local continent,x,y
    if Q.playerPosition then continent,x,y=Q.playerPosition() end
    for _,group in ipairs(rankedZones) do
        group.route=estimateRoute(group,team,source,quest,continent,x,y)
    end
    return {Zones=rankedZones,Dungeons=ranked(runs),DungeonPrep=ranked(preparation),Chains=ranked(chains),
        Solo=ranked(solo),Party=ranked(party)}
end
