-- Client-only bridge for animated simfphys materials. No simulation changes.
local enabled = CreateClientConVar("remix_track_uv", "1", false, false)
local nextScan, targets, writes, moves = 0, {}, 0, 0
local previous = setmetatable({}, {__mode="k"})
local function scan()
    local found = {}
    local function add(m)
        if type(m) ~= "IMaterial" or m:IsError() then return end
        if m:GetVector("$translate") then found[m] = true end
    end
    for _,ent in ipairs(ents.FindByClass("gmod_sent_vehicle_fphysics_base")) do
        local t = ent:GetTable()
        add(t.wheel_left_mat)
        add(t.wheel_right_mat)
        for k,m in pairs(t) do
            if type(m) == "IMaterial" and string.find(string.lower(tostring(k)), "track", 1, true) then add(m) end
        end
        local def = gred and gred.simfphys and ent.GetSpawn_List and gred.simfphys[ent:GetSpawn_List()]
        local tracks = def and def.Tracks
        for i = 0, #ent:GetMaterials()-1 do
            local name = ent:GetSubMaterial(i)
            if name and name:sub(1,1) == "!" and (name:lower():find("track",1,true)
                or (tracks and (i == tracks.LeftTrackID or i == tracks.RightTrackID))) then
                add(Material(name))
            end
        end
    end
    targets = found
end
local matrix = Matrix()
hook.Add("PreRender","MaxRemixTrackUV",function()
    if not enabled:GetBool() then return end
    if RealTime() >= nextScan then
        nextScan = RealTime()+1
        scan()
    end
    for m in pairs(targets) do
        local v = m:GetVector("$translate")
        if v then
            local old = previous[m]
            if old and (old.x ~= v.x or old.y ~= v.y) then moves = moves+1 end
            previous[m] = v
            matrix:SetTranslation(v)
            m:SetMatrix("$basetexturetransform",matrix)
            if m:GetTexture("$bumpmap") then m:SetMatrix("$bumptransform",matrix) end
            writes = writes+1
        end
    end
end)
concommand.Add("remix_track_status",function()
    print("[Remix UV] materials",table.Count(targets),"offset changes",moves,"writes",writes)
end)
