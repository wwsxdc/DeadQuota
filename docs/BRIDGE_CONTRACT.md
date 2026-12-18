# BRIDGE_CONTRACT v1.0

Контракт между Lua-адаптером мода DeadQuota (Project Zomboid B42.23, Kahlua Lua 5.1) и серверным backend: чистый Lua `sim_core` (эталон) или Rust через `PzRust`.
**Нормативны два артефакта:** эталонный код `sim_core/*.lua` и файл `golden_vectors.json` (11 сценариев, ~400 шагов). Этот документ их описывает; при расхождении прав golden-файл.

Объём Rust: **серверная** логика — адаптация вируса, крикуны (автомат), хазарды, кампания (циклы, дедлайны, фазы, провал), оборона Очага, сирена, маяк.
**Клиентский** backend (`DirectorPick`, `weather`) остаётся на Lua навсегда: `client_core.lua`, в Rust не переносится и в golden не входит. Клиентский экземпляр фасада никогда не использует `PzRust`.

## 0. Общие правила
- Данные между слоями — только плоские таблицы: числа, строки, булевы, массивы, словари. Никаких userdata PZ.
- Идентификаторы: игрок `pid` = `getOnlineID()` (int), `name` = `getUsername()`; зомби `zid` = `getOnlineID()` (int >= 0); транспорт `vid` = `getId()` (int).
- Время: `now_h` — мировые часы (`getWorldAgeHours`, float); `hour` — время суток 0..24 (float); `t_s` / `t` — реальные секунды (`getTimestampMs()/1000`, float, монотонно). Каждое событие несёт нужное ему время явно, backend часов не читает.
- Числа — IEEE double (Lua). Целые передаются как целые значения double. Сравнение в тестах: целые точно, дробные с относительной погрешностью 1e-9.
- Конкатенация чисел в строках логов (`LOG.detail`) — как в Lua `tostring`: формат `%.14g` (`25`, `12.5`, не `25.0`).
- Порядок команд внутри одного события/тика **значим** и совпадает с эталоном. Команда `STATE_DIRTY` добавляется в конец каждого `dispatch`, кроме `MarkSound` и `SaveRequested` (и в конец `tick`, если тик дал хотя бы одну команду).
- Пустая таблица: `[]` и `{}` равны. Порядок ключей объектов не важен.
- Неизвестное событие: `dispatch` возвращает `false` и ничего не меняет. Неизвестный `query` возвращает `nil`.

## 1. PRNG
Парк-Миллера: `s = (s * 48271) % 2147483647`, начальное `s = floor(abs(seed)) % 2147483647`, ноль заменяется на 1. Без битовых операций, все промежуточные < 2^53.
- `int(n)` = `next() % n` (0..n-1); `range(a,b)` = `a + next() % (b-a)` (a..b-1); `float()` = `(next()-1)/(2147483646)`.
- Эталон для seed 1: `48271, 182605794, 1291394886, 1914720637, 2078669041`.
- Состояние `{s=int}` хранится в `State.adapt.rng` и входит в `getState()`. Если его нет, создаётся `{s = config.seed or 1}`.
Единственные потребители: `AdaptInit` (1 вызов `int(4)`), `ZombieKill` (при `branch=="melee"`: `int(100)`), `VehicleImpact` (при `engine`: `int(10000)`, затем при срабатывании `range(3,6)`), `Weaken` (`range(1,3)`).

## 2. Фасад (`backend_facade.lua`, Lua, остаётся в моде)
```
Backend.init(config, state)         -- один раз; state = { campaign = table?, adapt = table? }; возвращает true
Backend.dispatch(type, payload)     -- -> boolean (false: неизвестное событие)
Backend.tick(dt, snapshot)
Backend.pollCommands() -> Command[] -- очищает очередь
Backend.query(name, payload) -> any
Backend.getState() -> State         -- { campaign = {...}, adapt = {...} }
Backend.reset() / Backend.ready() / Backend.mode() -> "lua" | "rust"
```
`PzRust` должен предоставить: `isReady()`, `init(config,state)`, `tick(dt,snapshot)`, `dispatch(type,payload)`, `query(name,payload)`, `pollCommands()`, `getState()`.
Если `PzRust` существует и `PzRust.isReady()==true`, каждый вызов фасада идёт в Rust под `pcall`. **Откат:** любая ошибка Rust (исключение; для `pollCommands` и `getState` — ответ не таблица) логируется `error.backend`, экземпляр переключается на Lua `sim_core` до конца сессии, а Lua-ядро пересоздаётся из **последнего State, который вернул `getState()`** (кэш фасада). Поэтому адаптер вызывает `getState()` после каждой пачки команд с `STATE_DIRTY`. Ошибка `init` оставляет Lua. Клиентский backend (`client_core`) не использует Rust.

## 3. Владение State
**Владелец State — backend.** Адаптер отдаёт `state` один раз в `init` и потом только читает `getState()` (Lua-режим: живая таблица, она же `ModData`; Rust-режим: копия, которую адаптер обновляет после `STATE_DIRTY`). Запись из адаптера запрещена (проверяется тестом `test.py`); адаптер меняет State **только** событиями, в том числе универсальным `StatePatch`.
Сохранение: Lua-режим — `State.campaign` и `State.adapt` это `ModData`-таблицы, ничего копировать не нужно. Rust-режим — команда `SAVE_STATE{state}` (после `SaveRequested`, который шлётся на `OnSave`).

### 3.1 State.campaign (по умолчанию создаётся в `init`, если нет `fob`)
| поле | тип | назначение |
|---|---|---|
| `fob` | `{initialized:bool, x,y,z}` | передовая база; по умолчанию `{initialized=false}` |
| `pod` | `{x,y,z}` | клетка Drop Pod (ставит адаптер) |
| `cycle` | int 1..3 | цикл квоты (по умолчанию 1) |
| `cycleEndHour` | float | дедлайн цикла (мировые часы) |
| `quotaTarget`, `quotaProgress` | int | цель и очки; `quotaProgress` может отсутствовать до первого цикла |
| `requiredSpecial` | string? | `"BlackBox"`/`"BioSample"` для цикла |
| `requiredSpecialCount`, `deliveredSpecialCount` | int | |
| `credits` | int | кредиты (0) |
| `finish` | float | мировой час стерилизации |
| `phase` | int 1..4 | фаза стерилизации (1) |
| `fails` | int | подряд проваленных циклов (0) |
| `locked`, `failed`, `won`, `cleared`, `scaling`, `beacon` | bool | флаги кампании |
| `hold` | float | секунды удержания маяка (0) |
| `sirenDue` | float? | мировой час начала сирены; `pulses` int?, `pulseAt` float? — состояние сирены |
| `localNight` | int | номер ночи цикла (0); `inNight` bool, `surge` bool, `surgeDone` bool, `surgeEnd` float, `surgeHour` float — ночь и выброс |
| `jammerActiveTonight`, `radarUpgraded`, `fast`, `cool` | bool | улучшения/глушилка |
| `sites` | `[{x,y,z,burnt:bool,heat:int 1..3}]` | Очаги (создаются из `config.sites`) |
| `rig` | int? (индекс `sites`) | активная термитная установка; `work` float, `pro` bool, `jam` bool, `jammed` bool, `fix` float?, `tech` string?, `wave` float — оборона |
| `nightCrates` | `[{id,site,x,y,dx,dy,lootType,price,opened:bool,placed:bool?}]` | ночные контейнеры |
| `samples`,`values`,`chilled` | `{[itemId string]=...}` | сроки (мировой час), цена и флаг охлаждения био-образцов |
| `drops` | `[{id,kind,x,y,z,due,landed:bool,cursor}]` | сбросы снабжения (по умолчанию `[]`) |
| `serial` | int | счётчик id (0) |
| `crash` | `{[name string]=due_h}` | отходняк стимулятора |
| `opening`, `opener`, `endOpen` | string?, string?, float? | вскрытие ночного контейнера (читает адаптер) |
Поля, которых нет в таблице, но их ставит адаптер через `StatePatch`, backend обязан хранить как есть.

### 3.2 State.adapt
`{ lv={vehicle,melee,fire,firearm,blood:int 0..3}, points={same keys: float}, seed:string, scan:float (мировой час следующего скана), cooldown:float (реальные секунды эха), frenzy={x,y,z,untilTime}?, rng={s:int} }`.
Создаётся событием `AdaptInit` только если `adapt.lv` нет: `lv={vehicle=1,melee=0,fire=0,firearm=0,blood=0}`, `points` нули, `scan=now_h+6`, `cooldown=0`, `seed = KEYS[rng:int(4)+1]` где `KEYS={"melee","fire","firearm","blood"}`, `lv[seed]=1`.

## 4. Config (`init`)
`{ seed:int, limits:{vehicle,melee,fire,firearm,blood: [t1,t2,t3]}, center:{x,y,z}, bases:[int,int,int], special:{["2"]="BlackBox",["3"]="BioSample"}, sites:[{x,y,z}] }`.
`special` ключи — номера циклов (в Lua числовые, в JSON строки).
Квота: `floor(bases[c] * (100 + 40*(max(1,online)-1)) / 100)` — **целая арифметика процентов** (350·1.4 в double даёт 489.99…, должно быть ровно 490).

## 5. События (`dispatch`)
Команды перечислены в порядке выдачи. Отсутствующее поле — `nil`.

### Адаптация
| событие | payload | эффект |
|---|---|---|
| `AdaptInit` | `{now_h}` | см. 3.2 |
| `ZombieKill` | `{branch:"fire"\|"firearm"\|"melee"\|"blood"?, phase:int?(1), near:[{pid,x,y,z,mask:bool,medic:bool}]?}` | `points[branch] += phase>=2 ? 1.25 : 1`. При `branch=="melee"` ровно один `int(100)`; если `< 10*lv.melee`: для каждого `near` без `mask`: `ADD_SOUND{source_pid,x=floor,y=floor,z=floor,radius=14,volume=100}`, `SEND_CLIENT{target=pid,name="Exposure",payload={kind="spores",medic}}` |
| `VehicleImpact` | `{phase?, driver:bool, engine:bool, vid}` | `points.vehicle += mult`; `chance = {15,25,35}[lv.vehicle] or 0`, ×0.35 если `driver`; если `engine` и `int(10000) < chance*100`: `VEHICLE_SHUTOFF{vid,duration_s=range(3,6)}` |
| `WeaponShot` | `{pid,x,y,z,t_s,loud}` | всегда `MARK_SOUND{x,y,z}`; если `lv.firearm>=1` и `t_s >= adapt.cooldown`: `cooldown=t_s+90`, `ADD_SOUND{source_pid,x,y,z,radius={80,110,140}[lv],volume=100}`, `LURE{x,y,z,count=10}`, `SEND_CLIENT{target="all",name="BroadcastAlert",payload={text_code="echo",sound="DQ_ScreamerRoar",code="echo"}}` |
| `AdaptScan` | `{now_h, force?}` | пропуск, если не `force` и `now_h < adapt.scan`. Ключи в порядке `vehicle,melee,fire,firearm,blood`; для `lv=1..3`: если `points>=limits[k][lv]` и `lv > текущий` — поднять (может подняться несколько уровней). `scan=now_h+6`. Команды: `ALERT{code="mutation."..k..lv,target="all",label=k,level=lv,sound="DQ_Static"}` на каждый подъём; `LOG{event="scan",detail=k.." score="..points.." lv="..lv}` для всех 5 ключей; `SYNC_STATE{target="all"}` если были подъёмы |
| `Weaken` | `{}` | `k` = ключ с максимальным `lv` среди `{melee,fire,firearm,blood}` (первый при равенстве; `vehicle` не участвует); `lv[k]=max(0,lv-range(1,3))`; `points[k]=limits[k][lv] or 0`; `LOG{event="weaken",detail=k.." "..lv}` |
`Q:runner`: `U.runner` ниже. `MarkSound{x,y,z}`: запоминает громкую точку (без команд и без `STATE_DIRTY`).

### Крикуны
| `ScreamerStep` | `{id, dead:bool, down:bool, pos:{x,y,z}, near14:[{pid,x,y,z,sees:bool}], near90:[pid], t}` | автомат на каждого `id` (создаётся при первом шаге, состояние в памяти backend, не в State): `idle` и не `down`: первый `near14` с `sees` → `charging`, `untilTime=t+2.5`, `target={x,y,z}` игрока, `ZOMBIE_USELESS{zid,value=true}`. `charging`: если `down` → `ZOMBIE_USELESS{false}`, `idle`; иначе при `t>=untilTime`: `ZOMBIE_USELESS{false}`, `scream`, `frenzy` (`adapt.frenzy={x,y,z,untilTime=t+18}` в позиции зомби + `SEND_CLIENT{all,"Frenzy",{x,y,z}}`), `SEND_CLIENT{pid,"ScreamerShock",{id}}` каждому `near14`, `MARK_SOUND{pos}`, `ADD_SOUND{source_zid=id,pos,radius=75,volume=100}`, `LURE{target.x,y,z,count=6,exclude_zid=id}`, `untilTime=t+25`. `scream` → `cooldown`. `cooldown` и `t>=untilTime` → `idle`. При смене состояния `LOG{event="screamer."..state,detail=id}`. Затем `SEND_CLIENT{pid,"ScreamerUpdate",{x,y,z,id,state}}` каждому из `near90`. `dead=true`: автомат забывается, `SCREAMER_REMOVED{zid}` |
| `ScreamerRemove` | `{id}` | забыть автомат без команд |
| `ScreamersClear` | `{}` | забыть все |

### Кампания
| `CycleStart` | `{c, t, online}` | `cycle=c`, `cycleEndHour=t+72`, `quotaProgress=0`, `scaling=true`, `quotaTarget`, `requiredSpecial=config.special[c]`, `requiredSpecialCount = special?1:0`, `deliveredSpecialCount=0`, `fails=0`, `localNight = inNight?1:0`, `sites[*].heat=min(3,c)`; `ALERT{code="cycle",cycle=c,quota,target="all"}` |
| `CycleClose` | `{early:bool, now, online}` | не делает ничего если `cleared` или не `met`. `early`: `credits += floor(bases[cycle]/5)`, `ALERT{code="bonus",bonus,target="all"}`, `LOG{event="bonus"}`. Цикл<3 → `CycleStart(cycle+1, now)`, иначе `cleared=true, fails=0`, `ALERT{code="cleared"}`. В конце `SYNC_STATE{all}` |
| `Deadline` | `{t, hour, online}` | выход, если нет `finish` или `won` или `failed`. `t>=finish`: `failed=locked=true`, `beacon=surge=false`, `CLEAR_SCREAMERS`, `SEND_CLIENT{all,"SterilizationPhase",{phase=5}}`, `LOG{event="lost",detail="sterilization"}`, `SYNC_STATE`, конец. Иначе `left=finish-t`, `phase = left<=48 ? 4 : left<=96 ? 3 : left<=168 ? 2 : 1`; смена фазы: `LOG{event="phase"}`, `SEND_CLIENT{SterilizationPhase,{phase}}`, `SYNC_STATE`. Конец, если `t<cycleEndHour` или `cleared`/`locked`/`beacon`. Если `met` — `CycleClose(false,now=t)` и конец. Провал: `scaling=false`, `fails+=1`; `fails>=2` → `locked=true`, `ALERT{locked}`; иначе `credits=floor(credits/2)`, `cycleEndHour+=24`, `sirenDue = t + (22-hour)%24` (Lua `%`: результат неотрицательный), `ALERT{overtime}`; затем `SYNC_STATE` |
| `QuotaScale` | `{now_h, online}` | если `scaling` и `fob.initialized`: `t=target(cycle,online)`; если `t>quotaTarget` → `quotaTarget=t`, `LOG{scale}`, `SYNC_STATE`; если `quotaProgress>0` или `now_h>=cycleEndHour-69` → `scaling=false` |
| `Siren` | `{now_h, t_s}` | если `sirenDue` и `now_h>=sirenDue`: `pulses=3, sirenDue=nil, pulseAt=t_s`. Если `pulses` и `t_s>=pulseAt`: `LOG{siren,pulses}`, `ADD_SOUND{fob x,y,z,radius=90,volume=100}`, `ALERT{code="siren",sound="DQ_Siren",target="all"}`, `pulseAt=t_s+20`, `pulses-=1` (0 → nil) |
| `Beacon` | `{dt, held:bool}` | только при `beacon`: `hold = held ? hold+dt : 0`; `hold>=420` → `won=true, beacon=false, surge=false`, `CLEAR_SCREAMERS`, `ALERT{won}`; при смене `floor(hold)`: `LOG{hold}` если кратно 30, затем `SYNC_STATE` |

### Оборона Очага
| `OutbreakProgress` | `{dt, near:bool, fixing:bool}` | точка `b = sites[rig] or fob`. Нет `near`: если был `fix` — `fix=nil`, `SYNC_STATE`; конец. `wave -= dt` (nil=0); если `wave<=0` и не `surge`: `wave=30`, `WAVE{x,y,z=0,count=5,min=24,max=36,lure=12}`. Нет `rig` — конец. При `jam`: если `fix` — `fix -= dt` если `fixing` иначе `fix=nil`; `fix<=0` → `fix=nil, jam=false`; `SYNC_STATE` (только если `fix` был задан при входе в ветку); конец. Иначе `work -= dt`; `work<=75` и не `pro` и не `jammed` → `jam=jammed=true`, `ALERT{jam}`; иначе при `work<=0`: `b.burnt=true`, `quotaProgress+=500`, `credits+=500`, `LOG{burn,rig}`, `SEND_CLIENT{all,"OutbreakEvent",{id=rig,mode="burn"}}`, для каждого `nightCrates[c.site==rig]`: `opened=true`, `REMOVE_NIGHT{id}`; `rig=nil, work=nil, wave=0`; `SITE_PROPS`; **внутренний Weaken** (его команда `LOG weaken`, без отдельного события); `SYNC_STATE`; конец. Иначе `SYNC_STATE`, если `ceil(work)` изменился или `jam` |

### Прочее
| `StatePatch` | `{ops:[...]}` | операции над `State.campaign` (раздел 6) |
| `SaveRequested` | `{}` | `SAVE_STATE{state=<весь State>}`, без `STATE_DIRTY` |

## 6. StatePatch
Путь `path` — ключи через точку от `State.campaign`; сегмент `#N` — индекс массива (1-based), остальное — строковый ключ. Отсутствующие промежуточные таблицы создаются (кроме `del`/`delk`/`remove_at`, они молча ничего не делают).
| op | поля | действие |
|---|---|---|
| `set` | `path,value` | присвоить |
| `add` | `path,delta` | `x = (x or 0) + delta` |
| `del` | `path` | `x = nil` |
| `push` | `path,value` | добавить в конец массива (создаётся) |
| `remove_at` | `path,index` | `table.remove(массив, index)` |
| `setk` | `path,key,value` | `table[key] = value`; `key` — любая строка (в т.ч. с точками: имена игроков, id предметов) |
| `delk` | `path,key` | `table[key] = nil` |
Пути, которые использует адаптер (backend обязан их поддерживать как обычный `set`): `fob, pod, finish, serial(add), credits(add), quotaProgress(add), deliveredSpecialCount(add), jammerActiveTonight, beacon, inNight, localNight(add), surgeHour, surgeDone, surge, surgeEnd, opening/opener/endOpen, sites.#N.heat, nightCrates(push|set), nightCrates.#N.{x,y,placed,opened}, drops(push|remove_at), drops.#N.{landed,cursor}, rig,pro,work,jam,jammed,wave,fix,tech, samples|values|chilled|crash (setk/delk)`.

## 7. Tick
`Backend.tick(dt, snapshot)`; сейчас только `snapshot.hazard` (раз в секунду, строит адаптер):
`{ players:[{pid,name,x,y,z,light}], center:{x,y,z}, radius:750, night:bool, surge:bool, now_h:float, stress_dist:18 }` (`x,y,z` — floor координат).
Для каждого игрока по порядку: `outside = dist2D((x,y), center) > radius` (z приравнивается к 0). `outside`: если у игрока прежде не было `outside` → `ALERT{code="wall_exit",sound="DQ_Siren",target=pid}`; всегда `SEND_CLIENT{pid,"Exposure",{kind="wall"}}`; запомнить `outside` по имени. Если `State.campaign.crash[name] <= now_h`: удалить запись, `SEND_CLIENT{pid,"Exposure",{kind="crash"}}`. Если `night`: `alone = (#players>1)` и нет другого игрока в 18 клетках **с равным z** (`dist=99999` при разных z) → `SEND_CLIENT{pid,"Exposure",{kind="stress"}}`; если `light`: `MARK_SOUND{floor x,y,0}` и `ADD_SOUND{source_pid,x,y,z=0,radius = surge?75:32,volume=80}`. После цикла, если `surge` и есть запомненная точка: `LURE{точка,count=20}`, `ADD_SOUND{точка,radius=95,volume=100}` (без источника). Состояние `hazard.out` и точка — в памяти backend (не в State).

## 8. Запросы (`query`)
| name | payload | ответ |
|---|---|---|
| `levels` | – | `State.adapt.lv` |
| `points` | – | `State.adapt.points` |
| `runner` | `{id,night,phase,localNight,fails,now_h}` | bool: `night` и `(id*71 + floor(now_h/24)*31) % 100 < n`, где `n = phase==1?10:15`, `30` если `localNight>=3` или `fails>0`, `+10` если `phase==4` |
| `frenzy_at` | `{pos:{x,y,z},t}` | bool: `adapt.frenzy` есть, `untilTime>t`, `dist(pos,frenzy)<=28` (z должен совпасть, иначе 99999) |
| `fire_run_s` | – | `{5,8,12}[lv.fire]` или nil |
| `hazard_sound` | – | `{x,y,z}` или nil |
| `scream_state` | `{id}` | строка состояния или nil |
| `met` | – | bool: есть `quotaTarget` и `quotaProgress>=quotaTarget` и `deliveredSpecialCount>=requiredSpecialCount` (nil считается 0) |
Клиентские запросы (`weather`) не входят.

## 9. Команды (backend → адаптер)
Команда — таблица `{cmd=..., ...}`; адаптер исполняет по порядку.
| cmd | поля | действие в PZ |
|---|---|---|
| `ALERT` | `code, target:"all"|pid, sound?` + по коду: `cycle,quota` / `bonus` / `label,level` | текст по коду в адаптере, `D.alert` |
| `SEND_CLIENT` | `target:"all"|pid, name, payload` | `sendServerCommand("DeadQuota",name,payload)` |
| `ADD_SOUND` | `x,y,z,radius,volume, source_pid? | source_zid?` | `addSound` |
| `LURE` | `x,y,z,count, exclude_zid?` | притягивает ближайших зомби |
| `MARK_SOUND` | `x,y,z` | информация для адаптера, действие не требуется |
| `ZOMBIE_USELESS` | `zid,value` | `setUseless` |
| `VEHICLE_SHUTOFF` | `vid,duration_s` | заглушить двигатель на `duration_s` |
| `WAVE` | `x,y,z,count,min,max,lure` | приманка и спавн зомби |
| `REMOVE_NIGHT` | `id` | убрать объект ночного контейнера |
| `SITE_PROPS` | – | обновить объекты Очагов |
| `CLEAR_SCREAMERS` | – | убрать крикунов |
| `SCREAMER_REMOVED` | `zid` | забыть зомби в адаптере |
| `SYNC_STATE` | `target:"all"` | разослать клиентам `SyncState` |
| `LOG` | `event, detail` | запись в лог |
| `SAVE_STATE` | `state` | Rust-режим: записать State в ModData |
| `STATE_DIRTY` | – | State изменился: Rust-режим — обновить зеркало через `getState()` |
Точные формы всех команд — в `golden_vectors.json`.

## 10. Нерешённое / вне контракта
- Экономика (`QuotaServer`), ночное расписание (`NightServer`), выбор точек спауна крикунов остаются в Lua адаптере и пишут в State через `StatePatch`.
- Rust-режим зеркала адаптера обновляется целиком по `STATE_DIRTY`; дельта-протокол — по желанию Rust-сессии (потребует изменения контракта).
