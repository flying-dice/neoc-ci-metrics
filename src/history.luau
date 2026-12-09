--!nonstrict
local M={}
-- Retain latest attempt per run and order by workflow run number.
function M.upsert(history, record, limit)
    local byRun={}
    for _,old in ipairs(history) do byRun[old.run_id]=old end
    local prior=byRun[record.run_id]
    if not prior or record.attempt>=prior.attempt then byRun[record.run_id]=record end
    local sorted={}
    for _,entry in byRun do table.insert(sorted,entry) end
    table.sort(sorted,function(a,b)
        if a.run_number==b.run_number then return a.run_id<b.run_id end
        return a.run_number<b.run_number
    end)
    while #sorted>(limit or 100) do table.remove(sorted,1) end
    return sorted
end
-- No cross-architecture, cross-runtime or cross-workload comparison.
function M.series(history, latest, arch, operation, limit)
    local platform=latest.platforms[arch]
    if not platform or not platform.timings[operation] or not platform.fingerprint then return {} end
    local points={}
    for _,entry in ipairs(history) do
        local p=entry.platforms[arch]
        if entry.runtime==latest.runtime and p and p.fingerprint==platform.fingerprint then
            local v=p.timings[operation]
            if type(v)=="number" then table.insert(points,{value=v,run_id=entry.run_id}) end
        end
    end
    while #points>(limit or 12) do table.remove(points,1) end
    return points
end
return M
