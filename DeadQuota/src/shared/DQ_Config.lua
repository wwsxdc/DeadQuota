DQ = DQ or {}
DQ.Config = {
    -- Loose PNG sprites (no .pack): IsoSpriteManager.getSprite(name) loads them from the mod; see tools/process_assets.py
    hud={strip=false,track=false},   -- top screen plates: sterilization/quota strip and the tracked-route line (the Field GPS shows the route target now)
    sprites={blank="media/textures/dq_blank.png",terminal="media/textures/dq_fob_terminal.png",pod="media/textures/dq_drop_pod.png",rig="media/textures/dq_thermite_rig.png",
        night="media/textures/dq_night_crate.png",core="media/textures/dq_outbreak_core.png",
        coreBurned="media/textures/dq_outbreak_core_burned.png",patch="media/textures/dq_biomass_patch.png"},
    flight=25, center={x=8110,y=11600,z=0}, base={x=8164,y=11268,z=0},
    sites={{x=8106,y=11430,z=0},{x=8060,y=11708,z=0}},
    limits={vehicle={0,15,35},melee={25,55,95},fire={15,35,65},firearm={20,45,80},blood={20,45,80}},
    bases={350,800,1400},
    special={[2]="BlackBox",[3]="BioSample"},
    prices={
        ["Base.ElectronicsScrap"]=20,["Base.WalkieTalkie5"]=35,["Base.x2Scope"]=90,["Base.RadioBlack"]=30,
        ["Base.WalkieTalkie1"]=30,["Base.Bandage"]=25,["Base.Pills"]=30,
        ["Base.Antibiotics"]=45,["Base.SutureNeedle"]=35,["Base.Generator"]=110,
        ["Base.Generator_Yellow"]=110,["Base.Generator_Blue"]=110,["Base.Generator_Old"]=110,
        ["Base.CarBattery1"]=80,["Base.CarBattery2"]=90,["Base.CarBattery3"]=100,
        ["DeadQuota.ScreamerGland"]=130,["DeadQuota.BlackBox"]=250,["DeadQuota.SquadDogtag"]=180},
    Shop=require "DQ_ShopConfig"}
return DQ.Config
