# Golden vectors (golden_vectors.json)

Эталон поведения серверного backend (`sim_core/core.lua`) для проверки Rust-порта: 11 сценариев, ~400 шагов, полные итоговые State и `rng.s`.
Контракт: `BRIDGE_CONTRACT.md` (v1.0). Файл генерируется `tools/golden/make_golden.py` из Lua-ядра; `test.py` проверяет, что Lua-эталон не изменился (`--check`).

## Формат
```
{ "contract": 1, "format": {...}, "scenarios": [
  { "name", "description",
    "init": { "config": {...}, "state": {...} },      // Backend.init(config,state): state может быть {}
    "steps": [ { "op": "dispatch"|"tick"|"query"|"poll", ...input..., "expect": {...} } ],
    "final": { "state": {campaign:{...}, adapt:{...}}, "rng_s": <int> } } ] }
```
- `dispatch`: `{type,payload}` → `expect: {ok:bool, commands:[...]}` (команды = `pollCommands()` сразу после вызова).
- `tick`: `{dt,snapshot}` → `expect: {commands:[...]}`.
- `query`: `{name,payload}` → `expect: {result: ...}` (`null` = nil).
- `poll`: → `expect: {commands:[...]}`.
В конце сравнить `getState()` с `final.state` и `State.adapt.rng.s` с `final.rng_s`.

## Правила сравнения
Целые — точно; дробные — относительная погрешность 1e-9; `[]` == `{}` (пустая таблица Lua); порядок ключей объектов не важен;
порядок команд и элементов массивов значим; `SAVE_STATE.state` в файле заменён строкой `"__STATE__"` (сверяйте `getState()`);
ключи `special` и т.п. — строки в JSON (`"2"`), в Lua — числа; индексные сегменты путей `#N` используются как есть.
Строки `LOG.detail` форматируют числа как Lua `tostring` (`%.14g`).

## Сценарии
adapt_flow, adapt_high_levels (стартовый State с уровнями 3), screamer_fsm, hazard_ticks, campaign_cycles, campaign_loss, restored_world (init с сохранённым State, rng продолжается),
outbreak_normal, outbreak_engineer, state_patch_ops, mixed_session (несколько модулей на одном State и потоке rng).
