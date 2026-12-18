-- Generic State writes for the adapter (economy, night, kit... code that still lives in Lua). The backend owns State; the adapter
-- never assigns to it, it dispatches StatePatch{ops}. Path: dot separated keys; a segment starting with '#' is an array index
-- (1-based), anything else is a string key (so "samples.123" is the string key "123").
--   {op="set",path=,value=}  {op="add",path=,delta=}  {op="del",path=}  {op="push",path=,value=}  {op="remove_at",path=,index=}
--   {op="setk",path=<table>,key=<any string>,value=}  {op="delk",path=<table>,key=}   (dynamic keys that may contain dots: usernames, item ids)
local P={}

local function walk(root,path,create)
    local node,last=root,nil
    local parts={}
    for seg in string.gmatch(path,"[^%.]+") do parts[#parts+1]=seg end
    for i=1,#parts-1 do
        local k=parts[i]
        if string.sub(k,1,1)=="#" then k=tonumber(string.sub(k,2)) end
        local nxt=node[k]
        if nxt==nil then
            if not create then return nil end
            nxt={} node[k]=nxt
        end
        node=nxt
    end
    last=parts[#parts]
    if string.sub(last,1,1)=="#" then last=tonumber(string.sub(last,2)) end
    return node,last
end

function P.apply(root,ops)
    for _,op in ipairs(ops) do
        local node,k=walk(root,op.path,op.op~="del" and op.op~="delk")
        if node then
            if op.op=="set" then node[k]=op.value
            elseif op.op=="add" then node[k]=(node[k] or 0)+op.delta
            elseif op.op=="del" then node[k]=nil
            elseif op.op=="push" then node[k]=node[k] or {} node[k][#node[k]+1]=op.value
            elseif op.op=="setk" then node[k]=node[k] or {} node[k][op.key]=op.value
            elseif op.op=="delk" then if node[k] then node[k][op.key]=nil end
            elseif op.op=="remove_at" then if node[k] then table.remove(node[k],op.index) end
            end
        end
    end
end
return P
