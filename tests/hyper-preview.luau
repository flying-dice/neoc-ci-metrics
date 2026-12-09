--!nonstrict
-- Regression fixture: neoc-vnd-hyper CI run 48202162706 (2026-12-09).
-- Timing medians are transcribed from the kit's report in µs; no raw trial samples or fingerprint are inferred.
local fs=require("@lute/fs")
local process=require("@lute/process")
local json=require("@std/json")
local Render=require("../src/render")
local record=json.deserialize(fs.readFile and fs.readFile("tests/fixtures/hyper.json") or (function()
    local h=fs.open("tests/fixtures/hyper.json","r")
    local s=fs.read(h)
    fs.close(h)
    return s
end)())
local light=Render.svg({record},record,false)
local dark=Render.svg({record},record,true)
assert(light:find("94.3%%") and light:find("100.0%%") and light:find("Validation: failure",1,true))
assert(light:find("No prior sample",1,true))
print("HYPER_LIGHT:"..light)
print("HYPER_DARK:"..dark)
