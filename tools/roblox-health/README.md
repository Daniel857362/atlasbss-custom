# Roblox Health (Windows) / Диагностика Roblox

Two independent Windows PowerShell utilities, not loaded by Atlas. They do not change game state, close the client, trim RAM, inject code or transmit data. No administrator rights needed.

## Первый тест (12 часов)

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

Tests: synthetic monitor/CSV checks and 41 isolated cache fixtures passed in Windows PowerShell 5.1 and PowerShell 7. A real 12-hour session and FPS impact have not been tested; no real cache has been modified.