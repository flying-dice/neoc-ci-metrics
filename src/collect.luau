--!nonstrict
-- Native-module kit report adapter. Timings are seconds in bench.json.
local M = {}
function M.coverage(report)
    if type(report) ~= "string" then return nil end
    local first = report:match("^[^\r\n]+") or ""
    local covered, total = first:match(": (%d+)/(%d+) lines of src/ ran")
    covered, total = tonumber(covered), tonumber(total)
    if not covered or not total or total == 0 or covered > total then return nil end
    return {covered=covered, total=total}
end
function M.benchmarks(report)
    local out = {}
    if type(report) ~= "table" or type(report.operations) ~= "table" then return out end
    for name, entry in report.operations do
        if type(name) ~= "string" or type(entry) ~= "table" then continue end
        local times = type(entry.neoc) == "table" and entry.neoc.times or nil
        if type(times) ~= "table" or #times == 0 then continue end
        local sorted = {}
        for _, n in ipairs(times) do
            if type(n) ~= "number" or n <= 0 or n >= math.huge or n ~= n then break end
            table.insert(sorted,n)
        end
        if #sorted ~= #times then continue end
        table.sort(sorted)
        local mid = math.floor((#sorted+1)/2)
        local v = if #sorted%2 == 0 then (sorted[mid]+sorted[mid+1])/2 else sorted[mid]
        if v*1e6 < math.huge then out[name] = v*1e6 end
    end
    return out
end
return M
