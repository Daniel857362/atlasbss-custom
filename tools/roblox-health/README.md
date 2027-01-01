# Roblox Health (Windows) / Диагностика Roblox

Standalone Windows health tools, not loaded by Atlas. They do not change game state, close the client, trim RAM, inject code or transmit data. No administrator rights needed.

## Быстрый запуск двойным щелчком (без команд PowerShell)

Скачай/обнови **весь** репозиторий и распакуй ZIP, если скачивал архив. Открой в Проводнике папку `tools\roblox-health`.

1. Открой Roblox, зайди в игру. Дважды щёлкни **`Start-Diagnostics.cmd`**. Он запустит диагностику каждые ~15 секунд, максимум на 12 часов. Новый CSV создаётся только при наличии работающего клиента; имя уникальное.
2. Оставь окно открытым (можно свернуть). `Ctrl+C` останавливает только запись; игра не закрывается. При завершении исходной сессии Roblox наблюдение тоже прекращается.
3. После остановки записи дважды щёлкни **`Analyze-Log.cmd`**. Он покажет точный путь к последнему диагностическому CSV из своей папки. Нажми Enter, затем введи Y и нажми Enter для подтверждения. Для другого файла можно ввести полный путь или перетащить CSV прямо в приглашение консоли и нажать Enter; путь будет показан перед подтверждением. Q или отказ отменяет анализ.
4. Новый Markdown-отчёт (.md) появится рядом с CSV, ничего не перезаписывается. Оба окна остаются видимыми после завершения до нажатия любой клавиши.

**Папка журналов и отчётов:** `%LOCALAPPDATA%\AtlasRobloxHealth\Logs`. Чтобы открыть её, введи этот путь в адресной строке Проводника или в Win+R. Программа также показывает точные имена файлов в своём окне. Отчёт и логи содержат времена сессии и показатели ресурсов; не публикуй их без проверки.

Запускаторы работают через штатный Windows PowerShell без прав администратора. RemoteSigned задаётся только для дочерней сессии PowerShell, системная политика не меняется. Если локальная политика или пометка о загрузке из Интернета блокирует скрипт, изучи исходники и следуй инструкции в [Monitor](monitor.md); не отключай защиту. Никакого запуска Roblox, изменения игры, чистки/сброса RAM или кэша здесь нет. Анализ предполагает 15-секундные данные для диагностических логов своей папки; для ручного выбора других файлов используются обычные параметры анализатора.

## Первый тест (12 часов) — вручную через PowerShell

1. Запусти обычный клиент Roblox. Открой PowerShell в корне скачанной копии репозитория.
2. Проверь один снимок:

```powershell
.\tools\roblox-health\Measure-RobloxMemory.ps1 -Samples 1
```

3. Запусти монитор. Он записывает измерения каждые 5 минут, максимум около 12 часов. Имя CSV должно быть новым.

```powershell
.\tools\roblox-health\Measure-RobloxMemory.ps1 -CsvPath .\roblox-session.csv
```

Можно пользоваться клиентом как обычно; Ctrl+C останавливает только монитор. Запиши время, когда начались фризы, и FPS, если видишь его в игре. После закрытия клиента монитор прекращает наблюдение за его сессией. Для следующего запуска выбери другое имя CSV. Пришли файл для сравнения. Не публикуй его, если не хочешь раскрывать точные времена сессии.

- Working set — физическая память резидентных страниц процесса; Private — приватная выделенная память, не обязательно вся в RAM. Рост сам по себе не доказывает утечку.
- Available RAM — память, доступная всей системе. Сопоставляй с `PrivateDeltaMiB` при одинаковых настройках/нагрузке. Утилита не измеряет FPS и не исправляет лаги сама.

### Анализ статтеров

Для диагностики коротких фризов можно выбрать более частый режим: по умолчанию каждые 15 секунд, около часа, `-Samples 2881` — около 12 часов. Старый 5-минутный режим остаётся доступным.

```powershell
.\tools\roblox-health\Measure-RobloxMemory.ps1 -Diagnostics -Samples 2881 -CsvPath .\roblox-diagnostics.csv
```

После записи запусти анализатор (имя отчёта должно быть новым):

```powershell
.\tools\roblox-health\Analyze-RobloxHealth.ps1 -CsvPath .\roblox-diagnostics.csv -MaxGapSeconds 60 -MatchToleranceSeconds 30 -OutputPath .\roblox-analysis.md
```

Он проверяет рост приватной памяти, свободную RAM и подкачку, загрузку CPU (включая самое загруженное ядро), 3D GPU процесса и очередь диска. Данные могут быть неполными; 15-секундные замеры не измеряют кадры и могут пропустить короткий статтер. Для сопоставления конкретного фриза укажи наблюдавшееся время с часовым поясом через `-StutterUtc`, либо приложи независимые реальные frame-time данные в нормализованном CSV (см. [анализатор](analysis.md)). Это список возможных причин, не доказательство конкретной утечки или гарантированное исправление FPS.
Подробнее: [Monitor](monitor.md). Если PowerShell блокирует запуск, изучи исходник и следуй инструкции в этом документе без отключения защиты или изменения машинной политики.

## Кэш на диске (не ОЗУ)

Сначала просто посмотри состояние (можно во время игры):

```powershell
.\tools\roblox-health\Reset-RobloxCache.ps1
```

**Только после закрытия Player, Studio и launchers**: если нужен контролируемый тест свежего кэша, `-Apply -WhatIf` предварительно покажет предполагаемую операцию, `-Apply` переименует только каталог desktop Cache в резервный. Открывать Roblox до завершения команды нельзя. Удаления файлов нет, на диске место не освобождается, возможна повторная загрузка ресурсов. Возврат по точному BackupName описан в [Cache](CACHE.md). Не используй сброс автоматически каждые несколько часов: сначала сравни результаты двух сопоставимых сессий.

Источники: [Windows memory monitoring](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/using-performance-monitor-to-find-a-user-mode-memory-leak), [Roblox support cache troubleshooting](https://en.help.roblox.com/hc/en-us/articles/41932984382356-Roblox-Error-Failed-to-Load-Library), [Roblox support performance tips](https://en.help.roblox.com/hc/en-us/articles/203314150-How-to-Reduce-Lag-and-Speed-Up-Play).

Tests: synthetic monitor/CSV checks and 41 isolated cache fixtures passed in Windows PowerShell 5.1 and PowerShell 7. Launcher smoke tests cover the actual CMD commands with a short snapshot or isolated fixtures: no-client behavior, selecting and confirming/cancelling a local recording, and non-overwriting report creation. A real 12-hour session and FPS impact have not been tested; no real cache has been modified.