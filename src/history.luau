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
return M
