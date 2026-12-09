--!nonstrict
local History=require("./history")
local M={}
local function esc(s)
    return (tostring(s):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;"):gsub('"',"&quot;"):gsub("'","&apos;"):gsub("[%z\1-\8\11\12\14-\31]","?"))
end
local function keys(t)
    local result={}
    for k in t or {} do if type(k)=="string" then table.insert(result,k) end end
    table.sort(result)
    return result
end
local function short(s,n)
    if #s<=n then return s end
    -- Do not cut a multibyte UTF-8 character.
    local i=n-3
    while i>0 and string.byte(s,i+1)>=128 and string.byte(s,i+1)<192 do i-=1 end
    return s:sub(1,i).."..."
end
function M.svg(history,latest,dark)
    local c=if dark then {bg="#0d1117",panel="#161b22",border="#30363d",fg="#e6edf3",muted="#9da7b3",green="#3fb950",red="#f85149",blue="#58a6ff"} else {bg="#fff",panel="#f6f8fa",border="#d0d7de",fg="#1f2328",muted="#59636e",green="#1a7f37",red="#cf222e",blue="#0969da"}
    local parts={}
    local function add(s) table.insert(parts,s) end
    local function text(x,y,s,size,color,weight,anchor)
        add(string.format('<text x="%d" y="%d" font-size="%d" fill="%s" font-weight="%d" text-anchor="%s">%s</text>',x,y,size or 14,color or c.fg,weight or 400,anchor or "start",esc(s)))
    end
    local function rect(x,y,w,h,fill,stroke,rx)
        add(string.format('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="%d" fill="%s" stroke="%s"/>',x,y,w,h,rx or 9,fill or c.panel,stroke or c.border))
    end
    local function color(status)
        return if status=="success" then c.green elseif status=="failure" then c.red else c.muted
    end
    text(15,31,"Module health",23,c.fg,700)
    text(15,54,"Validation: "..latest.status,15,color(latest.status),600)
    text(345,54,"Run #"..latest.run_number,13,c.muted,500,"end")
    text(15,75,latest.commit:sub(1,7).." · "..latest.date:sub(1,10),13,c.muted)
    local y=88
    for _,metric in {{key="features",title="Feature coverage",detail="Gherkin .feature files"},{key="units",title="Unit coverage",detail="Rust unit tests"}} do
        rect(12,y,336,127)
        text(24,y+23,metric.title,17,c.fg,600)
        text(24,y+44,metric.detail,13,c.muted)
        for i,arch in ipairs({"amd64","arm64"}) do
            local p=latest.platforms[arch]
            local v=p and p.coverage and p.coverage[metric.key]
            local yy=y+68+(i-1)*28
            text(24,yy,arch,14,c.muted)
            if v then
                local pct=100*v.covered/v.total
                local fill=if pct==100 then c.green else c.red
                text(336,yy,string.format("%d/%d · %.1f%%",v.covered,v.total,pct),14,fill,600,"end")
                rect(24,yy+6,312,4,c.border,c.border,2)
                if pct>0 then rect(24,yy+6,312*pct/100,4,fill,fill,2) end
            else text(336,yy,"Unavailable",14,c.muted,500,"end") end
        end
        y+=137
    end
    text(15,y+20,"Platform validation",17,c.fg,700)
    y+=31
    local jobs=keys(latest.jobs)
    local h=math.max(40,#jobs*27+12)
    rect(12,y,336,h)
    for i,name in ipairs(jobs) do
        local yy=y+21+(i-1)*27
        local result=latest.jobs[name]
        text(24,yy,short(name,28),13)
        text(336,yy,result,13,color(result),600,"end")
        if i<#jobs then add(string.format('<path d="M24 %dH336" stroke="%s"/>',yy+7,c.border)) end
    end
    if #jobs==0 then text(24,y+24,"Unavailable",14,c.muted) end
    y+=h+23
    text(15,y,"Performance history",17,c.fg,700)
    y+=19
    text(15,y,"Module timings · lower is better",13,c.muted)
    y+=13
    for _,arch in {"amd64","arm64"} do
        local p=latest.platforms[arch]
        local timings=p and p.timings or {}
        local names=keys(timings)
        local height=math.max(68,39+#names*36)
        rect(12,y,336,height)
        text(24,y+23,"Linux · "..arch,15,c.fg,600)
        text(336,y+23,"Latest (µs)",12,c.muted,500,"end")
        if #names==0 then text(24,y+49,"Unavailable",14,c.muted) end
        for i,name in ipairs(names) do
            local yy=y+44+(i-1)*36
            local series=History.series(history,latest,arch,name)
            text(24,yy,short(name,18),13)
            text(336,yy,string.format("%.1f",timings[name]),15,c.fg,600,"end")
            if #series>=2 then
                local lo,hi=math.huge,-math.huge
                for _,point in ipairs(series) do lo=math.min(lo,point.value);hi=math.max(hi,point.value) end
                local points={}
                for j,point in ipairs(series) do
                    local px=150+(j-1)*65/(#series-1)
                    local py=yy+7-(if hi==lo then 8 else (point.value-lo)/(hi-lo)*16)
                    table.insert(points,string.format("%.2f,%.2f",px,py))
                end
                add('<polyline points="'..table.concat(points," ")..'" fill="none" stroke="'..c.blue..'" stroke-width="1.8"/>')
                local prev=series[#series-1].value
                text(336,yy+14,string.format("%+.1f%% vs prior",(timings[name]/prev-1)*100),11,c.muted,400,"end")
            else text(336,yy+14,"No prior sample",11,c.muted,400,"end") end
        end
        y+=height+10
    end
    text(15,y+10,"Sparklines independently scaled",12,c.muted)
    text(15,y+27,"Hosted runner timings vary · "..short(latest.runtime,18),12,c.muted)
    local height=y+40
    return string.format('<svg xmlns="http://www.w3.org/2000/svg" width="360" height="%d" viewBox="0 0 360 %d" role="img"><title>Module health</title><rect x="0.5" y="0.5" width="359" height="%d" rx="12" fill="%s" stroke="%s"/><g font-family="-apple-system,BlinkMacSystemFont,Segoe UI,Helvetica,Arial,sans-serif">',height,height,height-1,c.bg,c.border)..table.concat(parts)..'</g></svg>\n'
end
return M
