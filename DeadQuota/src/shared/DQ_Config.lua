DQ = DQ or {}
DQ.Config = {
    flight=25,
    bases={350,750,1300,2000,1500},
    special={[2]="BlackBox",[3]="BioSample",[4]="BioSample"},
    prices={
        ["Base.ElectronicsScrap"]=15,["Base.Battery"]=15,["Base.RadioBlack"]=30,
        ["Base.WalkieTalkie1"]=30,["Base.Bandage"]=25,["Base.Pills"]=30,
        ["Base.Antibiotics"]=45,["Base.SutureNeedle"]=35,["Base.Generator"]=110,
        ["Base.Generator_Yellow"]=110,["Base.Generator_Blue"]=110,["Base.Generator_Old"]=110,
        ["Base.CarBattery1"]=80,["Base.CarBattery2"]=90,["Base.CarBattery3"]=100,
        ["DeadQuota.ScreamerGland"]=130,["DeadQuota.BlackBox"]=250},
    Shop={
        {name="Канистра бензина",price=120,items={"Base.PetrolCan"}},
        {name="Патроны",price=160,items={"Base.Bullets9mmBox"}},
        {name="Боевая медицина",price=180,items={"Base.Bandage","Base.SutureNeedle","Base.Antibiotics","DeadQuota.Stimulant"}},
        {name="Ремкомплект авто",price=200,items={"Base.Screwdriver","Base.DuctTape","Base.Wrench"}},
        {name="Шумовая приманка",price=220,items={"Base.AlarmClock2"}},
        {name="Фонарь",price=260,items={"Base.Torch","Base.Battery"}},
        {name="Глушитель",price=320,items={"DeadQuota.Suppressor"}},
        {name="Глушилка на ночь",price=450,items={"DeadQuota.Jammer"}},
        {name="Апгрейд радара",price=500,items={}},
        {name="Сыворотка",price=650,items={"DeadQuota.Serum"}}
    }}
return DQ.Config
