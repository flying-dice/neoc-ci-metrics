--!nonstrict
local fs=require("@lute/fs")
local process=require("@lute/process")
local json=require("@std/json")
local Collect=require("./src/collect")
local History=require("./src/history")
local Render=require("./src/render")
local function read(path)
    if not fs.exists(path) then return nil end
    local h=fs.open(path,"r")
    local s=fs.read(h)
    fs.close(h)
    return s
end
local function write(path,s)
    local h=fs.open(path,"w+")
    fs.write(h,s)
    fs.close(h)
end
local function parse(path)
    local s=read(path)
    return if s then json.deserialize(s) else nil
end
local function report(path)
    local ok,v=pcall(parse,path)
    if not ok then print("Invalid report: "..path);return nil end
    return v
end
local env=process.env
local function required(k)
    local value=assert(env[k],"Missing "..k)
    return value
end
local function number(k)
    local n=tonumber(required(k))
    assert(n and n>=1 and n%1==0,"Invalid "..k)
    return n
end
local root,output=required("METRICS_REPORTS"),required("METRICS_OUTPUT")
local record={run_id=number("GITHUB_RUN_ID"),run_number=number("GITHUB_RUN_NUMBER"),attempt=number("GITHUB_RUN_ATTEMPT"),commit=required("GITHUB_SHA"),date=required("METRICS_DATE"),runtime=required("METRICS_RUNTIME"),status=required("METRICS_STATUS"),jobs=json.object({}),platforms=json.object({})}
local jobs=report(root.."/jobs.json") or {}
for _,job in ipairs(jobs) do
    if type(job)=="table" and type(job.name)=="string" and type(job.conclusion)=="string" and not job.name:find("publish metrics",1,true) then
        local name=job.name:gsub("^ci / ","")
        record.jobs[name]=job.conclusion
    end
end
for _,arch in {"amd64","arm64"} do
    local dir=root.."/metrics-"..arch.."-"..record.attempt
    local meta=report(dir.."/meta.json")
    local coverage=json.object({})
    coverage.features=Collect.coverage(read(dir.."/coverage-features.txt"))
    coverage.units=Collect.coverage(read(dir.."/coverage-units.txt"))
    record.platforms[arch]={coverage=coverage,timings=json.object(Collect.benchmarks(report(dir.."/bench.json"))),fingerprint=type(meta)=="table" and type(meta.fingerprint)=="string" and meta.fingerprint or nil}
end
local old=parse(output.."/history.json") or {}
assert(type(old)=="table","Invalid history")
local history=History.upsert(old,record,100)
local latest=assert(history[#history])
write(output.."/history.json",json.serialize(history,true).."\n")
write(output.."/latest.json",json.serialize(latest,true).."\n")
write(output.."/dashboard.light.svg",Render.svg(history,latest,false))
write(output.."/dashboard.dark.svg",Render.svg(history,latest,true))
