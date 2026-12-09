--!nonstrict
-- Production entry-point test: spawns `neoc run main.luau` exactly as CI does, against fixtures.
-- Run from the repository root: `neoc run tests/entrypoint.luau`.
-- tests/fixtures/hyper.json is a real record (neoc-vnd-hyper CI run 48202162706, 2026-12-09) used as existing history.
local fs=require("@lute/fs")
local process=require("@lute/process")
local json=require("@std/json")

local cwd=process.cwd()
local fixtures=cwd.."/tests/fixtures"
local tmpRoot=(process.env.RUNNER_TEMP or process.env.TMPDIR or "/tmp"):gsub("/$","")
local base=string.format("%s/neoc-ci-metrics-test-%d-%d",tmpRoot,os.time(),math.floor(os.clock()*1e6))

local created={}
local function mkdir(path)
    fs.mkdir(path)
    table.insert(created,{path=path,dir=true})
end
local function write(path,s)
    local h=fs.open(path,"w+")
    fs.write(h,s)
    fs.close(h)
end
local function read(path)
    local h=fs.open(path,"r")
    local s=fs.read(h)
    fs.close(h)
    return s
end
local function names(dir)
    local result={}
    for _,e in fs.listdir(dir) do table.insert(result,e.name) end
    table.sort(result)
    return result
end
local function cleanup()
    for i=#created,1,-1 do
        local c=created[i]
        if c.dir then
            for _,name in names(c.path) do pcall(fs.remove,c.path.."/"..name) end
            pcall(fs.rmdir,c.path)
        end
    end
end

-- Semantic equality; numbers compare with a tolerance for float rounding.
local function same(a,b)
    if type(a)=="number" and type(b)=="number" then return math.abs(a-b)<1e-9 end
    if type(a)~="table" or type(b)~="table" then return a==b end
    for k,v in a do if not same(v,b[k]) then return false end end
    for k in b do if a[k]==nil then return false end end
    return true
end
-- json objects carry a sentinel key; count only string keys.
local function count(t)
    local n=0
    for k in t do if type(k)=="string" then n+=1 end end
    return n
end
local function check(ok,message)
    if not ok then
        cleanup()
        error(message,2)
    end
end
local function expected(name)
    return json.deserialize(read(fixtures.."/expected/"..name))
end
local function load(path)
    return json.deserialize(read(path))
end

local HISTORIC_LIGHT="<svg><!-- historical light dashboard, outside this checkout --></svg>\n"
local HISTORIC_DARK="<svg><!-- historical dark dashboard, outside this checkout --></svg>\n"
local function newOutput(name,history)
    local dir=base.."/"..name
    mkdir(dir)
    write(dir.."/dashboard.light.svg",HISTORIC_LIGHT)
    write(dir.."/dashboard.dark.svg",HISTORIC_DARK)
    if history~=nil then write(dir.."/history.json",history) end
    return dir
end
local function emptyReports(name)
    local dir=base.."/"..name
    mkdir(dir)
    return dir
end

-- Run the real entry point. Reports and output are directories; the rest are workflow-style environment values.
local function collect(reports,output,run,status,overrides)
    local env={
        METRICS_REPORTS=reports,METRICS_OUTPUT=output,
        GITHUB_RUN_ID=tostring(run.id),GITHUB_RUN_NUMBER=tostring(run.number),GITHUB_RUN_ATTEMPT=tostring(run.attempt),
        GITHUB_SHA="0123456789abcdef0123456789abcdef01234567",METRICS_DATE="2026-12-09T02:00:00Z",METRICS_RUNTIME="0.3.0",METRICS_STATUS=status,
    }
    for k,v in overrides or {} do env[k]=v end
    return process.run({process.execPath(),"run","main.luau"},{env=env})
end
local function ok(result,label)
    check(result.ok,label.." failed: "..tostring(result.stderr))
end
-- Collector output is data only; the historical dashboards beside it are never written or removed.
local function checkOutput(dir,label)
    check(read(dir.."/dashboard.light.svg")==HISTORIC_LIGHT,label..": light dashboard modified")
    check(read(dir.."/dashboard.dark.svg")==HISTORIC_DARK,label..": dark dashboard modified")
    local files=names(dir)
    check(table.concat(files,",")=="dashboard.dark.svg,dashboard.light.svg,history.json,latest.json",label..": unexpected outputs "..table.concat(files,","))
    for _,file in {"history.json","latest.json"} do
        local s=read(dir.."/"..file)
        check(s:sub(-2)=="}\n" or s:sub(-2)=="]\n",label..": "..file.." must end with a newline")
    end
end

mkdir(base)
local hyper=load(fixtures.."/hyper.json")
local measuredReports=fixtures.."/reports-measured"
local seed=json.serialize({hyper},true).."\n"

-- 1. No reports and no history: every measurement stays unavailable.
do
    local out=newOutput("missing-out")
    local r=collect(emptyReports("missing-reports"),out,{id=48202162999,number=4,attempt=1},"failure")
    ok(r,"missing reports")
    checkOutput(out,"missing reports")
    local latest=load(out.."/latest.json")
    check(same(latest,expected("latest-missing.json")),"missing reports: latest.json differs from golden")
    local history=load(out.."/history.json")
    check(#history==1 and same(history[1],latest),"missing reports: history should hold only the latest run")
end

-- 2. Measured reports on top of real Hyper history: coverage, jobs, medians, fingerprint, ordering.
local out=newOutput("measured-out",seed)
do
    local r=collect(measuredReports,out,{id=48202162999,number=4,attempt=1},"success")
    ok(r,"measured reports")
    checkOutput(out,"measured reports")
    local latest=load(out.."/latest.json")
    check(same(latest,expected("latest-measured.json")),"measured reports: latest.json differs from golden")
    check(same(load(out.."/history.json"),expected("history-measured.json")),"measured reports: history.json differs from golden")
    check(same(load(out.."/history.json")[1],hyper),"measured reports: real Hyper record was not preserved")
    check(latest.jobs["publish metrics"]==nil and latest.jobs["ci / kit (linux/arm64)"]==nil,"measured reports: job names must be normalised and publisher excluded")
    check(latest.platforms.amd64.fingerprint=="workload-a" and latest.platforms.arm64.fingerprint==nil,"measured reports: fingerprint mismatch")
    check(latest.platforms.amd64.timings.unmeasured==nil and latest.platforms.amd64.timings.bad_sample==nil,"measured reports: unmeasured operations must be omitted")
    check(latest.platforms.arm64.coverage.units==nil and latest.platforms.arm64.coverage.features.covered==9,"measured reports: independent coverage mismatch")
end

-- 3. Stale runs. The output now holds Hyper (run_number 3) and run 4 attempt 1.
do
    -- An older completed run is kept in history but cannot replace the latest snapshot.
    local r=collect(measuredReports,out,{id=48202162000,number=2,attempt=1},"success")
    ok(r,"older run")
    checkOutput(out,"older run")
    local history=load(out.."/history.json")
    check(#history==3 and history[1].run_number==2 and history[3].run_number==4,"older run: history must be ordered by run number")
    check(same(load(out.."/latest.json"),expected("latest-measured.json")),"older run: latest.json was replaced")

    -- A later attempt of the same run replaces its prior attempt.
    r=collect(emptyReports("retry-reports"),out,{id=48202162999,number=4,attempt=2},"failure")
    ok(r,"retry attempt")
    history=load(out.."/history.json")
    local latest=load(out.."/latest.json")
    check(#history==3 and latest.attempt==2 and latest.status=="failure" and count(latest.platforms.amd64.timings)==0,"retry attempt: prior attempt was not replaced")
    check(history[3].attempt==2,"retry attempt: history must hold the retry")

    -- A stale (lower) attempt arriving afterwards must not replace the retry.
    r=collect(measuredReports,out,{id=48202162999,number=4,attempt=1},"success")
    ok(r,"stale attempt")
    check(same(load(out.."/latest.json"),latest) and load(out.."/history.json")[3].attempt==2,"stale attempt: replaced a newer attempt")

    -- Re-delivery of the same attempt is idempotent.
    r=collect(emptyReports("redeliver-reports"),out,{id=48202162999,number=4,attempt=2},"failure")
    ok(r,"same attempt")
    check(#load(out.."/history.json")==3 and same(load(out.."/latest.json"),latest),"same attempt: not idempotent")
    checkOutput(out,"stale attempt")
end

-- 4. History is bounded to 100 runs; the oldest are dropped.
do
    local records={}
    for i=1,100 do
        table.insert(records,{run_id=i,run_number=i,attempt=1,commit="abcdef0",date="2026-12-09T00:00:00Z",runtime="0.3.0",status="success",jobs=json.object({}),platforms=json.object({})})
    end
    local bounded=newOutput("bounded-out",json.serialize(records,true).."\n")
    local r=collect(emptyReports("bounded-reports"),bounded,{id=101,number=101,attempt=1},"success")
    ok(r,"bounded history")
    checkOutput(bounded,"bounded history")
    local history=load(bounded.."/history.json")
    check(#history==100 and history[1].run_number==2 and history[100].run_number==101,"bounded history: expected runs 2..101")
    check(load(bounded.."/latest.json").run_number==101,"bounded history: latest must be run 101")
end

-- 5. Invalid input fails closed and leaves existing data untouched.
do
    local corrupt=newOutput("corrupt-out","{not json")
    local r=collect(emptyReports("corrupt-reports"),corrupt,{id=1,number=1,attempt=1},"success")
    check(not r.ok,"corrupt history must fail")
    check(read(corrupt.."/history.json")=="{not json" and not fs.exists(corrupt.."/latest.json"),"corrupt history: output modified")
    check(read(corrupt.."/dashboard.light.svg")==HISTORIC_LIGHT and read(corrupt.."/dashboard.dark.svg")==HISTORIC_DARK,"corrupt history: dashboards modified")
    local scalar=newOutput("scalar-out",'"history"')
    r=collect(emptyReports("scalar-reports"),scalar,{id=1,number=1,attempt=1},"success")
    check(not r.ok and read(scalar.."/history.json")=='"history"',"non-table history must fail unchanged")
    local env=newOutput("env-out")
    r=collect(emptyReports("env-reports"),env,{id=1,number=1,attempt=1},"success",{GITHUB_RUN_ID="0"})
    check(not r.ok and #names(env)==2,"invalid run id must fail without writing data")
end

cleanup()
print("Entry-point tests passed")
