-- Copyright (C) 2026 Skip Cruse (f8al)
-- SPDX-License-Identifier: GPL-3.0-only

local _, Q = ...
local P=Polestar
local f=CreateFrame("Frame","QFFWindow",UIParent,"BasicFrameTemplateWithInset")
f:SetSize(670,500)
f:SetPoint("CENTER")
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart",f.StartMoving)
f:SetScript("OnDragStop",f.StopMovingOrSizing)
f:Hide()
table.insert(UISpecialFrames,"QFFWindow")
local function label(x,y,font,width)
    local t=f:CreateFontString(nil,"OVERLAY",font)
    t:SetPoint("TOPLEFT",x,y)
    t:SetWidth(width or 620)
    t:SetJustifyH("LEFT")
    t:SetWordWrap(false)
    return t
end
label(15,-5,"GameFontNormal"):SetText("Quest Friends Forever")
local status=label(22,-74,"GameFontHighlight")
local lines={}
for i=1,19 do lines[i]=label(22,-86-i*18,"GameFontHighlight") end
local tab,offset,rows="Dashboard",0,{}
local function draw()
    offset=math.max(0,math.min(offset,#rows-#lines))
    for i,t in ipairs(lines) do t:SetText(rows[offset+i] or "") end
end
f:EnableMouseWheel(true)
f:SetScript("OnMouseWheel",function(_,delta) offset=offset-delta*3 draw() end)
local catalog,dungeonInfo,dungeonQuests,plan
local function index()
    if Q.source.name=='Questie' then return {} end
    local d=P.Dungeons
    if not d or not d.Load() then return end
    local result={}
    dungeonInfo,dungeonQuests={},{}
    for _,run in ipairs(d.List()) do
        if run.kind~="raid" then
            dungeonInfo[run.name]=run
            for _,q in ipairs(d.Quests(run.key)) do
                if q.id then
                    result[q.id]=run.name
                    dungeonQuests[q.id]=q
                end
            end
        end
    end
    return result
end
local function render()
    if not f:IsShown() or InCombatLockdown() then return end
    rows={}
    local function put(s) rows[#rows+1]=s end
    local function heading(s) put("|cffffc35c"..s.."|r") end
    local team={{name="You",state=Q.mine}}
    local missing={}
    for key in pairs(Q.units) do
        if Q.peers[key] then team[#team+1]=Q.peers[key]
        else missing[#missing+1]=key end
    end
    if tab=="Solo" and not next(Q.units) then
        for _,p in pairs(QFFSaved or {}) do team[#team+1]=p end
    end
    table.sort(missing)
    local localPlayer=table.remove(team,1)
    table.sort(team,function(a,b) return a.name<b.name end)
    table.insert(team,1,localPlayer)
    status:SetText(Q.status or (#missing>0 and "Waiting for QFF from "..table.concat(missing,", ")
        or (Q.source.name.."   /   "..#team.." players   /   "..tab.."   /   Scroll for more")))
    if tab=="Gear" then
        status:SetText("Dungeon gear   /   Ranked by players benefiting, then distinct items")
        Q.gear.show(put,heading)
        return draw()
    end
    if Q.status then Q.changed=false return draw() end
    if tab=="Solo" and not next(Q.units) then
        for i=2,#team do heading(team[i].name.."   Last seen "..date("%b %d %H:%M",team[i].stamp)) end
        put("Only quests already completed by everyone else. Branch choices may still matter.")
    end
    if #team<2 and tab~="Party" and tab~="Dungeons" then
        heading("Find your quest friends")
        put("Group with another QFF player to compare quests. Use Party to see your log.")
        put("Solo uses saved results from your last synced group when you are alone.")
        return draw()
    end
    if #missing>0 and tab~="Party" then
        put("Waiting for the whole party before ranking. Each player needs QFF and a quest provider.")
        return draw()
    end
    if not plan or Q.changed then
        catalog=catalog or index()
        plan=Q.plan(team,catalog or {})
        Q.changed=false
    end
    if not catalog then put("Dungeon classification unavailable. Enable Polestar Codex and reload.") end
    local function group(g,limit)
        local route=g.route
        heading(g.name.."   /   "..#g.rows.." quests")
        local ordered=g.rows
        if route then
            put(("   Route: %d/%d quests, %.1f min walking, %.1f min saved"):format(
                #route.rows,#g.rows,route.travelMinutes,route.savedMinutes))
            if route.xpPerHour then
                put(("   Your quest XP/hour: ~%d   /   Rewards known for %d/%d routed quests"):format(
                    math.floor(route.xpPerHour+0.5),route.xpCount,#route.rows))
            else
                put("   Your quest XP/hour: reward data unavailable")
            end
            ordered={}
            local routed={}
            for _,r in ipairs(route.rows) do
                ordered[#ordered+1],routed[r.id]=r,true
            end
            for _,r in ipairs(g.rows) do
                if not routed[r.id] then ordered[#ordered+1]=r end
            end
        end
        if g.unresolved and g.unresolved>0 then
            put("   No route found for "..g.unresolved.." party member(s)")
        end
        for i,r in ipairs(ordered) do
            if limit and i>limit then break end
            local prefix=route and i<=#route.rows and ("   "..i..". ") or "   "
            put(prefix..r.title)
            put("      |cff87d9cb"..r.detail.."|r")
        end
    end
    if tab=="Dashboard" then
        local a,b=plan.Zones[1],plan.Dungeons[1]
        local best=(b and (not a or b.score>a.score)) and b or a
        heading("What should we do next?")
        if best then
            put("Shared quests score two points plus one per player already on the quest.")
            group(best,5)
        else put("No shared pickups or active quests found. Check Chains.") end
        if plan.Chains[1] then heading("Possible catch up") group(plan.Chains[1],3) end
    elseif tab=="Dungeons" then
        Q.progressChanged=false
        local log=Q.source.readLog()
        local faction=UnitFactionGroup and UnitFactionGroup("player")
        local factionKey=({Alliance="A",Horde="H"})[faction]
        if #plan.DungeonPrep>0 then
            put("Before entering: confirm access, assign roles, repair and check supplies.")
        else
            put("No dungeon quests in your party's active or estimated pickup lists.")
        end
        for _,g in ipairs(plan.DungeonPrep) do
            heading(g.name.."   /   "..#g.rows.." quests to prepare")
            local info=dungeonInfo and dungeonInfo[g.name]
            if info then
                local facts={}
                if info.minLevel then
                    local levels=tostring(info.minLevel)
                    if info.maxLevel and info.maxLevel~=info.minLevel then levels=levels.."-"..info.maxLevel end
                    facts[#facts+1]="Recommended level "..levels
                end
                if info.zoneName then facts[#facts+1]="Entrance: "..info.zoneName end
                if #facts>0 then put("   "..table.concat(facts,"   /   ")) end
                if info.attune and (info.attune[factionKey] or 0)>0 then
                    local d=P.Dungeons
                    if d.Attunements then
                        for _,access in ipairs(d.Attunements(info.key,factionKey) or {}) do
                            local who=({each="each player",one="one player"})[access.need]
                            local name=access.name or (access.item and access.item.name)
                            if name then
                                put("   Check access: "..name..(who and " ("..who..")" or ""))
                            end
                        end
                    else
                        put("   Review keys and attunement requirements in Polestar Codex.")
                    end
                end
            end
            for _,r in ipairs(g.rows) do
                local q=dungeonQuests and dungeonQuests[r.id]
                put("   "..r.title..(q and q.inside and "   /   Dungeon objective" or ""))
                for _,p in ipairs(team) do
                    local state=p.state[r.id]
                    local statusText=({D="Turned in",P="Check pickup",A="In log"})[state]
                    if state=="P" and q then
                        local giver=q.start and q.start.name or (q.startItem and q.startItem.name)
                        if giver then statusText=statusText.." from "..giver end
                        if q.start and q.start.inside then statusText=statusText.." (inside)" end
                    elseif state=="A" then
                        local playerCounts=Q.counts[p.name]
                        local value=p==team[1] and log[r.id] or (playerCounts and playerCounts[r.id])
                        local objectives=Q.objectiveCounts(value)
                        if objectives and #objectives>0 then
                            local complete=0
                            for _,objective in ipairs(objectives) do
                                if objective[2]>0 and objective[1]==objective[2] then complete=complete+1 end
                            end
                            if complete==#objectives then
                                local receiver=q and q.finish and q.finish.name
                                statusText="Objectives complete"..(receiver and " / Turn in to "..receiver or "")
                            else
                                statusText=("%d/%d objectives complete"):format(complete,#objectives)
                            end
                        end
                    end
                    if not statusText then
                        local steps
                        for _,path in ipairs(r.catchUp or {}) do
                            if path.name==p.name then steps=path.steps break end
                        end
                        if steps then
                            local first=Q.source.GetQuestTitle(steps[1]) or ("Quest "..steps[1])
                            statusText="Start with "..first..(#steps>1 and ("   /   "..#steps.." steps in Chains") or "")
                        else statusText="Check eligibility" end
                    end
                    put("      |cff87d9cb"..p.name..": "..statusText.."|r")
                end
            end
        end
    elseif tab=="Party" then
        local logs={You=Q.source.readLog()}
        for _,m in ipairs(P and P.Party and P.Party.Members() or {}) do logs[m.key]=m.quests end
        for _,g in ipairs(plan.Party) do
            for _,r in ipairs(g.rows) do
                heading(r.title)
                for _,p in ipairs(team) do
                    if p.state[r.id]=="A" then
                        local data=Q.counts[p.name] or logs[p.name]
                        local counts=data and data[r.id]
                        if type(counts)=="table" then
                            local out={}
                            for i,c in ipairs(counts) do out[i]=c[1].."/"..c[2] end
                            counts=table.concat(out,", ")
                        end
                        put("   "..p.name.."    "..(counts or "Active"))
                    end
                end
            end
        end
    else
        if tab=="Chains" then put("Possible catch-up steps. Confirm eligibility before starting.") end
        if tab=="Zones" then put("Travel uses pickup and turn-in markers. XP includes a 4 min allowance per quest.") end
        for _,g in ipairs(plan[tab]) do group(g) end
    end
    if tab~="Dungeons" and plan[tab] and #plan[tab]==0 then put("No matching quests yet.") end
    draw()
end
local function button(text,x,y,w,action)
    local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
    b:SetSize(w,25)
    b:SetPoint("TOPLEFT",x,y)
    b:SetText(text)
    b:SetScript("OnClick",action)
end
for i,name in ipairs({"Dashboard","Zones","Chains","Dungeons","Party","Solo","Gear"}) do
    button(name,13+(i-1)*92,-35,91,function()
        if name=="Gear" then Q.gear.open() end
        tab,offset,plan=name,0,nil
        render()
    end)
end
button("What should we do next?",18,-454,220,function()
    tab,offset,plan="Dashboard",0,nil
    render()
end)
button("Sync",560,-454,90,Q.refresh)
label(250,-462,"GameFontNormalSmall",305):SetText("Pickup = estimated    /    ? = unknown or locked")
SLASH_QUESTFRIENDSFOREVER1="/qff"
SlashCmdList.QUESTFRIENDSFOREVER=function(arg)
    arg=arg:match("^%s*(.-)%s*$"):lower()
    if arg=="help" then
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("QFF: /qff opens the planner. /qff sync refreshes the party.")
            DEFAULT_CHAT_FRAME:AddMessage("QFF: /qff auto, /qff polestar or /qff questie selects a provider.")
            DEFAULT_CHAT_FRAME:AddMessage("QFF: /qff alerts on|off controls objective alerts. /qff ring plays the ring.")
            DEFAULT_CHAT_FRAME:AddMessage("QFF: /qff want <itemID> toggles an item on your wishlist.")
        end
        return
    end
    if arg=="ring" then
        local played=PlaySoundFile and PlaySoundFile("Interface\\AddOns\\QuestFriendsForever\\QuestFriendsForever.mp3","SFX")
        if not played and DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("QFF: Could not play the ring. Check your sound effects settings.")
        end
        return
    end
    local wanted=tonumber(arg:match("^want%s+(%d+)$"))
    if wanted and wanted>0 and wanted<100000000 then
        QFFWishlist=QFFWishlist or {}
        if QFFWishlist[wanted] then QFFWishlist[wanted]=nil else QFFWishlist[wanted]=true end
        tab,offset="Gear",0
        Q.gear.open()
    end
    if arg=="alerts on" or arg=="alerts off" then
        local enabled=arg=="alerts on"
        Q.setObjectiveAlerts(enabled)
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("QFF: Shared objective alerts "..(enabled and "enabled." or "disabled."))
        end
        return
    end
    if arg=="questie" or arg=="polestar" or arg=="auto" then
        catalog,dungeonInfo,dungeonQuests,plan=nil,nil,nil,nil
        Q.switch(arg)
    end
    if arg=="sync"  then Q.refresh() end
    if f:IsShown() and arg=="" then f:Hide() else f:Show() plan=nil render() end
end
C_Timer.NewTicker(1,function() if Q.changed or tab=="Party" or tab=="Gear" or (tab=="Dungeons" and Q.progressChanged) then render() end end)
