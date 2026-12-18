# План миграции DeadQuota в формат Rust-ready (шаг 1: аудит)

Статус: **аудит, код не менялся**. База: `DeadQuota/src` (версия 0.4.0, 32 Lua-файла в `src`, ~3 350 строк, без файлов, генерируемых при сборке).
Правило проекта: мод на 100% работает на чистом Lua; Rust подключается через `PzRust` и может быть недоступен.
Оценки нагрузки ниже сделаны **чтением кода**, а не профилировщиком. Это гипотезы приоритета; перед переносом нужен замер
(см. раздел «Замеры»).

## 1. Целевые слои
```
src/shared/sim_core/*.lua      чистый Lua, без PZ API; позже = Rust (State, PRNG, расчёты, автоматы)
src/shared/backend_facade.lua  Backend.init/tick/dispatch/pollCommands; PzRust если готов, иначе sim_core
src/server/pz_adapter/*.lua    снимок мира -> Backend; команды Backend -> движок PZ   (остаётся Lua)
src/client/pz_adapter/*.lua    то же для клиента (UI, свет, звук)                      (остаётся Lua)
```
Клиентский backend нужен только для расчётов без PZ (выбор эмбиента, бегуны); UI, свет, звук остаются в адаптере.

## 2. Распределение модулей

Метки: `MIGRATE_TO_RUST` / `KEEP_IN_LUA` / `SPLIT`. Нагрузка: ▲▲▲ высокая, ▲▲ средняя, ▲ низкая (оценка по коду).

### Сервер
| Файл | Строк | Метка | Что внутри / обоснование | Нагрузка |
|---|---:|---|---|---|
| `server/DQ_State.lua` | 212 | **SPLIT** | `tick` каждые 0.5 с + `minute`: цикл квот, дедлайны, фазы стерилизации, пульсы сирены, удержание маяка (чистая логика -> `sim_core.campaign`). Остаётся в Lua: `ModData.getOrCreate`, `sendServerCommand`, `addSound`, `D.alert`, `D.sync` (сборка пакета), `getOnlinePlayers` | ▲▲ (0.5 с, перебор игроков) |
| `server/DQ_QuotaServer.lua` | 224 | **SPLIT** | Расчёт цены предметов, образцы 400/500/120, магазин, апгрейды, досрочное закрытие, кредиты -> `sim_core.economy`. Остаётся: создание контейнеров/объектов (`IsoObject`), `ItemContainer`, выдача предметов, `PlaceFOB`, подбор груза | ▲ (по команде) |
| `server/DQ_NightServer.lua` | 182 | **SPLIT** | Расписание ночи, случайные точки контейнеров 150-450 клеток, смещение радара, эскалация по цене -> `sim_core.night`. Остаётся: `materialize` (объекты в мире, `LoadGridsquare`), проверка инструмента, вскрытие | ▲▲ (раз в минуту + LoadGridsquare) |
| `server/DQ_OutbreakServer.lua` | 148 | **SPLIT** | `progress(s,dt)`: прогресс термита, заклинивание, волны раз в 30 с, награда -> `sim_core.outbreak`. Остаётся: стартовый набор, `take` предмета, `D.spawn`/`pathToLocation`, Hotwire/Patch/Dress (транспорт, инвентарь) | ▲▲ (каждые 0.5 с во время обороны) |
| `server/DQ_ScreamerServer.lua` | 165 | **SPLIT** | Автомат состояний крикуна (idle/charging/scream/cooldown, таймеры 2.5/25 с), лимит 2, выбор игрока и точки спауна -> `sim_core.screamer`. Остаётся: `addZombiesInOutfit`, `z:pathToLocation`, `setUseless`, `addSound`, отправка `ScreamerUpdate` | ▲▲▲ (`screamStep` каждые 0.5 с; `spawnStep` раз в минуту с перебором игроков и кандидатов) |
| `server/DQ_AdaptServer.lua` | 177 | **SPLIT** | Очки мутаций (`add`, `scan`, пороги 15/35/65...), уровни, затухание, `D.runner` (шанс спринтера) -> `sim_core.adapt`. Остаётся: хуки `OnZombieDead`/`OnWeaponHitCharacter`/`OnPlayerAttackFinished` (только пробрасывают событие), применение эффектов к зомби (`doZombieSpeed`, `StopBurning`, урон `IsoThumpable`, глушение двигателя) | ▲▲▲ (`updateMutation` для каждого быстрого зомби раз в секунду; события убийств) |
| `server/DQ_Hazards.lua` | 41 | **SPLIT** | Раз в секунду: стена спор (расстояние до центра), «кооп-стресс» (O(n²) расстояний между игроками), шум от света -> `sim_core.hazard`. Остаётся: `addSound`, `D.alert`, `getTorchStrength`/`getVehicle` как поля снимка | ▲▲ (O(n²) по игрокам, `D.lure`) |
| `server/DQ_Sites.lua` | 65 | **KEEP_IN_LUA** | Объекты на тайлах (ядро, коврики, установка). Геометрия колец `patchSpot` тривиальна; не переносить | ▲ (раз в минуту) |
| `server/DQ_Commands.lua` | 33 | **KEEP_IN_LUA** | Роутер `OnClientCommand`: лимит частоты, проверки. После перехода — тонкий проброс `Backend.dispatch("ClientCommand", ...)` | ▲ |
| `server/DQ_Debug.lua` | 184 | **KEEP_IN_LUA** | Админские инструменты, спавн, время | - |

### Общий слой (`shared`)
| Файл | Строк | Метка | Обоснование |
|---|---:|---|---|
| `shared/DQ_Config.lua` | 39 | **SPLIT** | Чистые данные (кривая квот, цены, пороги, координаты) переходят в `sim_core.config` / передаются в `Backend.init(config)`. Имена спрайтов (`sprites`) остаются в Lua |
| `shared/DQ_Utils.lua` | 53 | **SPLIT** | `D.dist`, `D.target`, `D.stage`, `D.night`, `D.runner` -> `sim_core.util` (чисто). `D.now/hour/sec/pos/square/each/sample` обращаются к PZ и остаются в адаптере |
| `shared/DQ_Log.lua` | 57 | **KEEP_IN_LUA** | `getModStorage`, `getTimestampMs`; логгер адаптера. `sim_core` получает колбэк `log` |
| `shared/DQ_World.lua`, `DQ_Collision.lua`, `NPCs/DQ_Professions.lua` | 12/28/30 | **KEEP_IN_LUA** | Настройки и регистрация в движке (`IsoFlagType`, `CharacterProfession`) |
| сгенерированные (`DQ_Scenes`, `DQ_SoundList`, `DQ_SpriteOffsets`) | - | **KEEP_IN_LUA** | Декларативные данные для клиента |

### Клиент
| Файл | Строк | Метка | Обоснование | Нагрузка |
|---|---:|---|---|---|
| `client/DQ_NightClient.lua` | 135 | **SPLIT** | `OnZombieUpdate` (вызов **на каждого зомби каждый кадр**): решение о спринте через `D.runner`, throttle 0.6 с -> решение в `sim_core.adapt.runner(id, state)`; остаётся `z:doZombieSpeed`. Погода (`weather`: туман/температура по фазе и расстоянию до Очагов) -> `sim_core.weather`; запись в `ClimateManager` остаётся. Exposure-эффекты, свет и фары остаются | ▲▲▲ (горячий путь клиента) |
| `client/DQ_Atmosphere.lua` | 158 | **SPLIT** | Режиссёр эмбиента (пул, веса, кулдаун, без повторов) -> `sim_core.director`. Свет FOB, интро, HUD, петли звука остаются | ▲ |
| `client/DQ_ScreamerClient.lua` | 117 | **KEEP_IN_LUA** | Лампы, эмиттеры, аура по зомби (`OnZombieUpdate` дешёв после определения). Только PZ-объекты | ▲▲ |
| `client/DQ_PropGlow.lua` | 79 | **KEEP_IN_LUA** (оптимизировать) | Каждые 3 с обходит до 37x37=1369 клеток через `getGridSquare`/`getObjects`. Это вызовы PZ, в Rust не вынести. Решение: перейти на события/реестр объектов (клиент знает позиции из `SyncState`) вместо сканирования | ▲▲▲ (самый тяжёлый клиентский цикл по числу вызовов API) |
| `client/DQ_SceneRunner.lua` | 158 | **KEEP_IN_LUA** | Очередь сцен, эмиттеры, пролёт; PZ-звук |  ▲ |
| `client/DQ_Flare.lua`, `DQ_GPSUI.lua`, `DQ_Shock.lua`, `DQ_Navigation.lua`, `DQ_TerminalUI.lua`, `DQ_SampleHUD.lua`, `DQ_LootTooltip.lua`, `DQ_DebugPanel.lua`, `DQ_DebugKey.lua`, `DQ_Tune.lua` | | **KEEP_IN_LUA** | UI/HUD, ISPanel, звук, свет. Математика компаса и маршрутов тривиальна |
| `client/DQ_NetClient.lua` | 85 | **KEEP_IN_LUA** | Роутер `OnServerCommand`, кэш состояния, алерты. Станет приёмником `Commands` для клиента |

## 3. Приоритет переноса (по убыванию эффекта)
1. **Адаптация вируса** (`DQ_AdaptServer` + `D.runner` + клиентский `OnZombieUpdate`): единственный код, выполняемый для каждого зомби; много мелких таблиц (`fast`, `fire`, `stalls`) -> GC.
2. **Автомат крикунов** (`screamStep`/`spawnStep`): таймеры, перебор игроков и кандидатов спауна.
3. **Hazards + кооп-стресс** (O(n²) по игрокам раз в секунду) и **глобальный `tick`** (`DQ_State`).
4. **Ночное расписание и оборона Очага** (`nightStep`, `progress`).
5. **Экономика/квоты** (по командам, переносится ради тестируемости, не из-за скорости).
6. Директор эмбиента и погода (низкая нагрузка, чистая логика, удобно для проверки контракта).

## 4. Что мешает чистому `sim_core` сейчас (смешанные места)
- `D.state()` напрямую читает `ModData`; во многих функциях `s` — это живая `ModData`-таблица (допустимо: плоская).
- Случайность через `ZombRand` (спавн, ночные точки, смещение радара, `D.runner`) -> заменить на `rng`.
- Решения, привязанные к PZ-объектам: `D.near(p,b,r)` берёт `getX()` игрока; `p:getUsername()` как ключ состояния; `getOnlinePlayers():size()` в тике.
- Проверки инвентаря внутри логики (`containsTypeRecurse`, `D.take`) -> снимок содержит факты (`inv`), команды `REMOVE_ITEM`.
- Спавн зомби: валидность клетки знает только движок (`D.free`) -> протокол «кандидаты -> `SpawnResult`» (см. контракт).

## 4a. Статус внедрения (0.4.x)
| Модуль | Состояние |
|---|---|
| `backend_facade`, `sim_core/{rng,util,core}` | готовы, покрыты `simtest.lua`; автоматический откат на Lua при ошибке `PzRust` |
| `sim_core/adapt` (очки, пороги, ослабление, эхо, остановка двигателя, споры, спринт) | перенесён; `DQ_AdaptServer` только читает мир и применяет эффекты |
| `sim_core/hazard` (стена спор, стресс, шум света, приманка выброса) | перенесён; `DQ_Hazards` строит снимок раз в секунду |
| `sim_core/screamer` (автомат состояний) | перенесён; выбор точки спауна (`spawnStep`) пока в Lua |
| `sim_core/campaign` (циклы, дедлайны, фазы, провал, сирена, маяк, масштабирование квоты) | перенесён; `DQ_State` — тонкая оболочка (`D.start/close/deadline` = `D.emit`) |
| `sim_core/outbreak` (термит, заклинивание, волны, награда) | перенесён; волна исполняется адаптером (`D.wave`) |
| `sim_core/weather`, `sim_core/director` (клиент) | перенесены; клиентский backend отдельный экземпляр |
| `economy` (`QuotaServer`), `night` (`NightServer`), выбор спауна крикунов (`spawnStep`), пропсы `DQ_Sites` | в очереди (шаг 5) |
| Профайлер `DQ_Prof` | готов (панель F10: Profile ON/OFF, Profile dump) — замеры нужно снять в игре |
Правило чистоты `sim_core` проверяется в `test.py`: файлы не могут упоминать PZ API (список запрещённых имён в тесте).

## 4b. Передача в Rust (контракт v1.0)
Владелец State — backend; адаптер пишет только `D.patch`/события (проверяется `test.py`). Фасад проксирует все методы в `PzRust` под `pcall` с откатом на Lua
из последнего State. Эталон поведения — `tools/golden/golden_vectors.json` (11 сценариев). Пакет для Rust-сессии: `python tools/make_rust_handoff.py`.
Клиентский backend (`client_core`: погода, режиссёр) остаётся на Lua.

## 5. Порядок внедрения (предложение)
1. `backend_facade.lua` + `sim_core/util.lua`, `rng.lua` (PRNG splitmix32), `state.lua` (контейнер состояния).
2. Перенос `adapt` (очки/уровни/`runner`) как первый модуль целиком; адаптер шлёт `ZombieDead`/`WeaponHit`.
3. `screamer`, `hazard`, `campaign`, `night`, `outbreak`, `economy`, `director`.
4. На каждом шаге сохранять тесты (`stage*.lua`) зелёными и добавлять тесты `sim_core` на чистом Lua без моков PZ.

## 6. Замеры (нужны до переноса)
- Серверный `tick`/`minute`: время выполнения (`getTimestampMs`) по шагам, 10 игроков, 90 зомби.
- Клиент: вызовы `OnZombieUpdate` за кадр, время `DQ_PropGlow.scan`, `GC` (`collectgarbage("count")`).
Предлагаю добавить профайлер-обёртку `D.prof(label, fn)` и вывод в панель F10 прежде чем начинать перенос.
