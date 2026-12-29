-- Copyright (C) 2026 Skip Cruse (f8al)
-- SPDX-License-Identifier: GPL-3.0-only

local _,Q=...
local G={peers={},queue={}}
Q.gear=G
local catalog, mine, last, incoming, serial=nil,{},nil,{},0

local function index()
    local d=Polestar and Polestar.Dungeons
    if not d or not d.Load() then return end
    local list={}
    for _,run in ipairs(d.List()) do
        if run.kind~="raid" then
            local items={}
            for _,boss in ipairs(d.Bosses(run.key)) do
                for _,id in ipairs(boss.loot or {}) do items[id]=boss.name or "Boss" end
            end
            if next(items) then list[#list+1]={name=run.name,items=items,min=run.minLevel} end
        end
    end
    return list
end

function G.rank(list,team)
    local out={}
    for _,run in ipairs(list) do
        local seen,rows={},{}
        local people,contested=0,0
        for id,boss in pairs(run.items) do
            local names={}
            for who,state in pairs(team) do
                if state[id] then
                    if not seen[who] then people=people+1 seen[who]=true end
                    names[#names+1]=who..(state[id]=="P" and " (wanted)" or "")
                end
            end
            if #names>0 then
                table.sort(names)
                if #names>1 then contested=contested+1 end
                rows[#rows+1]={id=id,boss=boss,who=table.concat(names,", ")}
            end
        end
        if people>0 then
            table.sort(rows,function(a,b) return a.id<b.id end)
            out[#out+1]={name=run.name,people=people,rows=rows,contested=contested,min=run.min}
        end
    end
    table.sort(out,function(a,b)
        if a.people~=b.people then return a.people>b.people end
        if #a.rows~=#b.rows then return #a.rows>#b.rows end
        if a.contested~=b.contested then return a.contested<b.contested end
        return a.name<b.name
    end)
    return out
end

local function publish()
    if not G.active then return end
    local s=Q.encode(mine)
    if s==last then return end
    last=s
    serial=serial+1
    local n=math.max(1,math.ceil(#s/200))
    G.queue={}
    if n>64 then G.error="Too many gear targets to share." return end
    for i=1,n do
        G.queue[i]="G"..serial..":"..i..":"..n..":"..s:sub(200*i-199,200*i)
    end
end

function G.reset()
    incoming,G.peers,G.queue,last={},{},{},nil
    G.active=false
end

function G.receive(key,msg)
    if msg=="G?" then
        if G.active and #G.queue==0 and GetTime()>=(G.nextReply or 0) then
            G.nextReply=GetTime()+3
            last=nil
            publish()
        end
        return
    end
    local v,i,n,data=msg:match("^G(%d+):(%d+):(%d+):([AP%d]*)$")
    if not v then return end
    i,n=tonumber(i),tonumber(n)
    if i<1 or n>64 or i>n then return end
    local r=incoming[key]
    if not r or r.v~=v then r={v=v,n=n,count=0} incoming[key]=r end
    if r.n~=n or r[i] then return end
    r[i],r.count=data,r.count+1
    if r.count==n then
        incoming[key]=nil
        local state=Q.decode(table.concat(r,"",1,n))
        if state then G.peers[key]=state end
    end
end

function G.open()
    G.active=true
    last=nil
    G.request=true
    G.nextScan=0
end

function G.show(put,heading)
    if not G.active then put("Party changed. Click Gear again to share with this group.") return end
    catalog=catalog or index()
    local gear=Polestar and Polestar.Gear
    local auto=catalog and gear and gear.CanScore and gear.CanScore()
    if GetTime()>=(G.nextScan or 0) then
        G.nextScan=GetTime()+8
        mine={}
        for id in pairs(QFFWishlist or {}) do mine[id]="P" end
        G.pending=false
        if auto then
            for _,run in ipairs(catalog) do
                if not run.min or run.min<=UnitLevel("player")+3 then
                    for id in pairs(run.items) do
                        local link="item:"..id
                        local r=gear.CompareToEquipped(link)
                        if r and r.pending then G.pending=true
                        elseif r and (r.minLevel or 0)<=UnitLevel("player") and
                            (gear.IsUpgrade(link) or gear.FillsEmptySlot(link)) then mine[id]="A" end
                    end
                end
            end
        end
        publish()
    end
    local team={You=mine}
    local total,ready=1,1
    for key in pairs(Q.units) do
        total=total+1
        if G.peers[key] then ready=ready+1 team[key]=G.peers[key] end
    end
    heading(ready.."/"..total.." sharing   /   Have each player click Gear")
    put(auto and "Polestar gear scoring enabled" or "Manual mode. Automatic scoring needs Polestar and Forever Leveling BiS.")
    put("Toggle a wishlist item with /qff want 12345. Targets shared with this party.")
    local ids={}
    for id in pairs(QFFWishlist or {}) do ids[#ids+1]=id end
    table.sort(ids)
    if #ids>0 then put("Wanted: "..table.concat(ids,", ")) end
    if G.pending then put("Waiting for item data. Results may change.") end
    if G.error then put(G.error) end
    if not catalog then put("View rankings on a player with Polestar Codex enabled.") return end
    local results=G.rank(catalog,team)
    if #results==0 then put("No matching dungeon drops yet.") end
    for _,run in ipairs(results) do
        heading(run.name.."   /   "..run.people.." of "..total.." players   /   "..run.contested.." contested")
        for _,row in ipairs(run.rows) do
            local name=Polestar.Compat.GetItemName(row.id) or ("Item "..row.id)
            put("   "..row.boss.."   /   "..name)
            put("      |cff87d9cb"..row.who.."|r")
        end
    end
end
