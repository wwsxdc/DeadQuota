-- Ambient sound director: at most one random far sound every 150-270 real seconds (slower by day), never the same twice.
local D={}

-- st = {next=float,last=string?}; ctx = {t_s, night, fog, indoors, moving, near_site=bool}
-- returns scene id or nil
function D.pick(st,ctx,rng)
    if ctx.t_s<(st.next or 0) then return nil end
    st.next=ctx.t_s+rng:range(150,271)*(ctx.night and 1 or 1.4)
    if not ctx.night and rng:int(2)==0 then return nil end
    local pool={}
    local function add(id,w) if id~=st.last then for _=1,w do pool[#pool+1]=id end end end
    if ctx.indoors and not ctx.moving then add("amb_wetbreath",3) end
    if ctx.near_site then add("amb_deadradio",3) end
    if not ctx.indoors and (ctx.night or ctx.fog>0.4) then add("amb_apex",1) add("amb_tower",2) add("amb_uncanny",2) end
    if #pool==0 then return nil end
    st.last=pool[rng:int(#pool)+1]
    return st.last
end
return D
