DeadQuota 0.4.0 - тестовый сервер (профиль dq04)
=================================================

В архиве:
  Zomboid\mods\DeadQuota\          мод (B42). Нужен И на сервере, И у каждого игрока (версии должны совпадать, иначе кик по Lua checksum)
  Zomboid\Server\dq04*.ini/lua     профиль сервера dq04: пресет DeadQuota (старт 1 ноября 09:00, холодно, дожди, без воды и света, Rosewood)
  Collect-DeadQuota.ps1            сборка логов в zip (запускать правой кнопкой -> Выполнить с помощью PowerShell)

--- СЕРВЕР (Windows 11, dedicated server из Steam, "Project Zomboid Dedicated Server") ---
1. Закройте сервер, если запущен. Распакуйте архив. Папку Zomboid\ из архива скопируйте в C:\Users\<ИМЯ>\Zomboid\ (слить с существующей, "заменить" на вопросы).
   Должно получиться: C:\Users\<ИМЯ>\Zomboid\mods\DeadQuota\42\mod.info и C:\Users\<ИМЯ>\Zomboid\Server\dq04.ini
2. Мир должен быть НОВЫЙ. Если папка C:\Users\<ИМЯ>\Zomboid\Saves\Multiplayer\dq04 уже есть - удалите её (иначе пресет не применится).
3. Запуск из папки сервера (Steam -> ПКМ по Project Zomboid Dedicated Server -> Управление -> Просмотреть локальные файлы):
       StartServer64.bat -servername dq04
   Первый запуск спросит пароль администратора (логин admin) - придумайте и запомните. Дождитесь строки "SERVER STARTED".
4. Порты: на роутере проброс UDP 16261 и 16262 на этот ПК (и разрешить в брандмауэре Windows). Если пробросить нельзя - Tailscale / ZeroTier / Radmin VPN, тогда играйте по VPN-адресу.
5. Сервер не публичный (Public=false): подключение через "Join" -> IP:16261. Пароля на вход нет (Password= пусто в dq04.ini) - при необходимости впишите.

--- ИГРОК ---
1. Папку Zomboid\mods\DeadQuota из архива положите в C:\Users\<ИМЯ>\Zomboid\mods\ (то есть ...\Zomboid\mods\DeadQuota\42\mod.info).
2. Join -> IP:16261, создайте персонажа. Регион появления один: Rosewood.
3. Права админа (нужны для F9/F10): в консоли сервера (окно StartServer64) после входа игрока:
       setaccesslevel "ИМЯ_ИГРОКА" admin
   Игрок должен быть НЕ невидимым (режим невидимости ломает звуки).
4. F9 - спавн всех тестовых объектов рядом. F10 - панель (звуки, сцены, спавн, логи, профайлер).

--- ЛОГИ ---
  сервер: C:\Users\<ИМЯ>\Zomboid\mod_storage\deadquota\DeadQuota_server_*.log и C:\Users\<ИМЯ>\Zomboid\Logs\*DebugLog-server.txt
  клиент: C:\Users\<ИМЯ>\Zomboid\mod_storage\deadquota\DeadQuota_client_*.log и Zomboid\console.txt
  Collect-DeadQuota.ps1 собирает свежие логи DeadQuota в zip (на каждой машине отдельно).
