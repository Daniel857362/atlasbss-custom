# Toys: аудит исходного кода

Проверенная версия main: `129a57c73c91c0f853d7e4d5a0655e54ad6b3bf4`.

**Объём:** 4 вкладки внутри Toys, 11 групп, 64 прямых элемента с ID из `src/ui_schema/6.toys.luau:6–162` и их активные потребители, модальные окна, зависимости и имеющиеся тесты. В `toy_configs` 27 активных имён. Подпись «Session limits (0 = off)» не имеет ID; скрытые закомментированные секции исключены из числа 64. Дополнительные подэлементы модальных окон описаны ниже.

**Это статический аудит, не запуск игры.** Статусы не означают, что реальная версия исправно работает или что расход ресурсов безопасен. Никаких изменений основного скрипта, клиента, скрытых интерфейсов, запросов и автоматизации. Не проверяйте необратимые операции за счёт ценных ресурсов. Для записи уже наблюдавшихся результатов откройте [локальную карточку проверки](../offline/toys/index.html); никаких сетевых запросов, установки или доступа к Roblox не требуется.

## Результаты

- **17 привязано (wired):** в исходниках есть фактический обработчик/потребитель параметра, без утверждения о live-поведении.
- **35 частично (partial):** обработчик/параметр существует, но есть конкретная незавершённость/неподтверждённое завершение или недостаток защит.
- **12 заглушек (stub):** видимый UI без действующего потребителя: Gummy Beacon (3), Dapper Bear Shop (7), Nectar Condenser (2). Две дополнительные настройки Farm Winds относятся к частичным из-за отсутствующей привязки включения.
- Отчёт Dapper Bear Shop в Discord является отдельным механизмом отображения предложений и не реализует покупку, удаление, Show Real Potential или Wax Predictor в разделе Toys.
- **Auto Blender** отмечен TODO. Progression, Auto Moon Amulet, Auto Star Amulet и Hive находятся внутри комментариев схемы и не являются видимыми контролами Toys.

### Общие выявленные ограничения

1. **Общий результат Toys:** `src/features/toys.luau:329–344` + `src/services.luau:25–35`. Истечение ожидания изменения состояния может возвращать успешный результат, поэтому `src/tasks/main/toys.luau:204–210` может очистить счётчик ошибки без подтверждения действия. Не гарантирует ни перевод средства на кулдаун, ни фактический дроп. Это относится к общему запуску обычных игрушек и диспенсеров; отдельные ветки Wind Shrine и Sticker Printer имеют свою обработку.
2. **Награды:** `src/features/toys.luau:180–252` выполняет ограниченную по времени обработку наблюдаемых токенов; нет подтверждения происхождения всех собранных токенов или полного получения награды. У Sprout Summoner дальнейшая обработка требует отдельно включённых Sprouts. Привязки Auto Ant/Robo Pass не означают автоматический запуск соответствующих испытаний.
3. **Memory Match:** 5 вариантов связаны с общей задачей, есть отдельная обработка открытого меню, таймауты и защита от зависания. Но обработчик открытого матча не проверяет каждый конкретный переключатель (`src/tasks/main/menus.luau:53–104`), а blacklist не гарантирует, что исключённый предмет никогда не будет выбран при неизвестных плитках. Доступность зимней версии, ночные и иные требования зависят от игры. Реальные призы и затраты не проверялись.
4. **Farm Winds:** реализация выбора поля существует (`src/tasks/main/field_winds.luau`), но параметр `winds_farm` отсутствует в потребителях активного кода. `Manager.EnabledTasks` по умолчанию пуст (`src/core/manager.luau:16`); одной регистрации недостаточно. Параметр Allowed Fields участвует в частично реализованном модуле, но сама функция в текущем виде не подтверждается.
5. **Boosters:** имеется независимый учёт попыток использования Dice/Glitter, ограничения сессии, запрос подтверждения восстановления выбора и остановка дальнейших попыток при таймауте. Однако Require Field Booster означает недавнее использование любой машины в общей проверке, не обязательно выбранной сейчас (`src/tasks/main/boosters.luau:45–67`). Машины используют общий путь игрушек. Значения 0 для Dice/Glitter действительно исключают расход; счётчик увеличивается по попытке, а не только по подтверждённому результату.
6. **Sticker Printer:** `src/features/toys.luau:100–110,301–315` выбирает первый доступный отмеченный тип яйца без явного порядка пользователя. Окончание ожидания анимации не равно подтверждённому списанию. Отдельная Sticker Stacker/Discard ветка существует и осторожнее: ограничение по состоянию, ожидаемое подтверждение, прекращение на таймауте, сброс discard при загрузке и изменении списка. Не заявляется фактическое действие.
7. **Materials:** `src/features/materials.luau:93–173` содержит 13 типов с условиями наличия, интервала, пассивов и особых контекстов. Глобальный Auto Materials отключает глобальную конфигурацию, но не гарантирует отключение контекстного использования всех ресурсов. Модуль обновляет локальную отметку использования до подтверждения серверного результата, и нет общего лимита сессии. Реальный расход не проверен.
8. **Wind Shrine:** найдено использование Item Name, Amount, доступности предмета, кулдауна и баланса; бюджет сессии не определён. Check Favour при отсутствующих данных показывает 0, хотя фактическое значение может быть неизвестным (`src/features/wind_shrine.luau:67–71`).

## Все 64 элемента

Колонка статуса — именно состояние реализации, а не отметка успешного игрового теста. Имена UI оставлены на английском для поиска в игре.

### Toys (5)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Toys (`toys_enabled`) | wired | Master switch and setting refresh are connected. | `src/tasks/main/toys.luau:226–245` |
| Auto Honeystorm (`honeystorm`) | partial | Activation and bounded reward handling exist; confirmation and exact reward provenance are not guaranteed. | `src/tasks/main/toys.luau:35; src/features/toys.luau:180–252,329–350` |
| Auto Wealth Clock (`wealth_clock`) | partial | Normal and limited RBC routes exist; common activation timeout can be reported as success. | `src/tasks/main/toys.luau:34,71–83,175–224; src/features/toys.luau:329–344` |
| Auto Sprout Summoner (`sprout_summoner`) | partial | Handler exists; subsequent sprout observation depends on separately enabled Sprouts. Common activation confirmation gap. | `src/tasks/main/toys.luau:36; src/features/toys.luau:317–374` |
| Auto Meteor Shower (`meteor`) | partial | Mapped toy, with access requirements. Common activation confirmation gap; complete shower outcome unverified. | `src/tasks/main/toys.luau:37; src/features/toys.luau:69–97,329–344` |

### Dispensers (9)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Blueberry Dispenser (`dispenser_blueberry`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. | `src/tasks/main/toys.luau:47; src/features/toys.luau:69–97,112–178,329–344` |
| Auto Honey Dispenser (`dispenser_honey`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. | `src/tasks/main/toys.luau:48; src/features/toys.luau:69–97,112–178,329–344` |
| Auto Strawberry Dispenser (`dispenser_strawberry`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. | `src/tasks/main/toys.luau:49; src/features/toys.luau:69–97,112–178,329–344` |
| Auto Treat Dispenser (`dispenser_treat`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. | `src/tasks/main/toys.luau:50; src/features/toys.luau:69–97,112–178,329–344` |
| Auto Coconut Dispenser (`dispenser_coconut`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. Includes a crab-availability condition. | `src/tasks/main/toys.luau:51; src/features/toys.luau:69–97,112–178,329–344` |
| Auto Ant Pass Dispenser (`dispenser_antpass`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. Pass pickup is separate from starting the challenge. | `src/tasks/main/toys.luau:52; src/features/toys.luau:69–97,112–178,329–344` |
| Auto Robo Pass Dispenser (`dispenser_robopass`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. Pass pickup is separate from starting the challenge. | `src/tasks/main/toys.luau:53; src/features/toys.luau:69–97,112–178,329–344` |
| Auto Royal Jelly Dispenser (`dispenser_royaljelly`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. | `src/tasks/main/toys.luau:54; src/features/toys.luau:69–97,112–178,329–344` |
| Auto Glue Dispenser (`dispenser_glue`) | partial | Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. Requires Gumdrops and has a special travel route. | `src/tasks/main/toys.luau:55; src/features/toys.luau:69–97,112–178,329–344` |

### Beesmas (8)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Beesmas Feast (`beesmas_feast`) | partial | Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified. The schema conditionally displays this control. | `src/tasks/main/toys.luau:39; src/features/toys.luau:180–282,329–350` |
| Auto Candles (`candles`) | partial | Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified. | `src/tasks/main/toys.luau:40; src/features/toys.luau:180–282,329–350` |
| Auto Gingerbread House (`gingerbread_house`) | partial | Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified. | `src/tasks/main/toys.luau:41; src/features/toys.luau:180–282,329–350` |
| Auto Onett's Lid Art (`onett_lid_art`) | partial | Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified. | `src/tasks/main/toys.luau:42; src/features/toys.luau:180–282,329–350` |
| Auto Samovar (`samovar`) | partial | Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified. | `src/tasks/main/toys.luau:43; src/features/toys.luau:180–282,329–350` |
| Auto Stockings (`stockings`) | partial | Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified. | `src/tasks/main/toys.luau:44; src/features/toys.luau:180–282,329–350` |
| Auto Snow Machine (`snow_machine`) | partial | Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified. | `src/tasks/main/toys.luau:45; src/features/toys.luau:180–282,329–350` |
| Check Gingerbread House (`check_gingerbread_house`) | wired | Read-only playtime, construction and cooldown check plus estimated bears. Missing data returns an error; estimate not live-verified. | `src/tasks/main/toys.luau:258; src/features/gingerbread_house.luau:8–39` |

### Memory Match (6)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Memory Match (`memorymatch_basic`) | partial | Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified. | `src/tasks/main/toys.luau:57; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305` |
| Auto Mega Memory Match (`memorymatch_mega`) | partial | Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified. | `src/tasks/main/toys.luau:58; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305` |
| Auto Night Memory Match (`memorymatch_night`) | partial | Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified. | `src/tasks/main/toys.luau:59; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305` |
| Auto Extreme Memory Match (`memorymatch_extreme`) | partial | Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified. | `src/tasks/main/toys.luau:60; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305` |
| Auto Winter Memory Match (`memorymatch_winter`) | partial | Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified. Seasonal display condition. | `src/tasks/main/toys.luau:61; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305` |
| Configure Item Blacklist (`memorymatch_bl_open`) | partial | Modal, saved selection, reset/undo and blacklist reading exist. Blacklist guides known matching choices, not a guarantee of never selecting an excluded reward. | `src/ui_config_actions/library.luau:59–61; src/ui_modals/memory_match.luau:73–145; src/features/memory_match.luau:45–105,242–265` |

### Gummy Beacon (3)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Gummy Beacon (`gummy_beacon`) | stub | Task file contains only return nil. | `src/tasks/main/gummy_beacon.luau:1; src/tasks/setup.luau:47` |
| Auto Activate (`gummy_beacon_activate`) | stub | Activation entry is commented out and no active task implements it. | `src/tasks/main/toys.luau:66; src/tasks/main/gummy_beacon.luau:1` |
| Allowed Fields (`gummy_beacon_fields_bl`) | stub | List and reset/undo exist as UI state but there is no Gummy Beacon consumer. | `src/library/features/multi_selection.luau:7; src/tasks/main/gummy_beacon.luau:1` |

### Boosters (9)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Boosters (`boosters_enabled`) | partial | Both machine/item handling and field selection are wired. General toy outcome gap; real effect unverified. | `src/tasks/main/boosters.luau:15–114; src/tasks/main/field_boost.luau:7–23` |
| Require Field Booster (`boosters_required`) | partial | Implemented as a recent machine-use check; that observation is not restricted to the currently allowed machine list. | `src/tasks/main/boosters.luau:45–67` |
| Allowed Fields (`boosters_fields_bl`) | wired | Consumed by field selection; availability and expiry considered. | `src/features/boost_field.luau:5–25` |
| Allowed Boosters (`boosters_allowed`) | wired | Seven choices consumed by task; selection is not an execution confirmation. | `src/tasks/main/boosters.luau:40–84` |
| Minimum Field Boost To Farm (`boosters_min`) | wired | Used for choosing a sufficiently boosted field. | `src/tasks/main/field_boost.luau:11–17; src/tasks/main/boosters.luau:41` |
| Wanted Field Boost (`boosters_wanted`) | wired | Target threshold is used, not lower than the minimum. | `src/tasks/main/boosters.luau:41–44` |
| Min Time Left To Roll Dice (`boosters_dice_time`) | wired | Used as a time condition for dice. | `src/tasks/main/boosters.luau:69–76` |
| Dice Limit (`boosters_dice_limit`) | wired | Session limit counts attempted uses conservatively; 0 disables spending; pending timeout blocks more attempts until toggle. | `src/tasks/main/boosters.luau:11,77–101` |
| Glitter Limit (`boosters_glitter_limit`) | wired | Independent session limit counts attempted uses; 0 disables spending. | `src/tasks/main/boosters.luau:11,77–101` |

### Wind Shrine (6)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Wind Shrine (`windshrine`) | partial | Donation branch, balance and cooldown checks exist. No per-session resource cap; actual donation unverified. | `src/tasks/main/toys.luau:64; src/features/wind_shrine.luau:39–65` |
| Farm Winds (`winds_farm`) | partial | Field-selection logic exists, but the schema switch has no active enabling/cancellation binding. Task registration alone does not enable it. | `src/tasks/main/field_winds.luau:13–64; src/core/manager.luau:16,122; src/tasks/init.luau:124,171` |
| Allowed Fields (`winds_fields_bl`) | partial | Parameter is read by the partially connected task; the control is not proof the task runs. | `src/tasks/main/field_winds.luau:13–64; src/library/features/multi_selection.luau:7` |
| Item Name (`windshrine_item`) | wired | Configured name is read and checked; invalid change produces notification. | `src/features/wind_shrine.luau:11–31; src/tasks/main/toys.luau:248–255` |
| Amount (`windshrine_amount`) | wired | Numeric amount participates in balance and cooldown conditions. No explicit session budget. | `src/features/wind_shrine.luau:39–65; src/tasks/main/toys.luau:246` |
| Check Favour (`windshrine_check_favour`) | partial | Read-only display is wired but missing data is shown as 0, indistinguishable from actual zero in this path. | `src/tasks/main/toys.luau:257; src/features/wind_shrine.luau:67–71` |

### Stickers (7)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Sticker Stacker (`stacker`) | wired | Separate task, allowlist, protection checks, confirmation timeout and stop behavior are present. No actual spend confirmed. | `src/tasks/main/stacker.luau:46–123,143–176; src/features/stickers.luau:25–57,107–118` |
| Use Tickets If No Sticker (`stacker_tickets`) | wired | Opt-in ticket fallback, balance check; no session ticket cap or reserve. | `src/features/stickers.luau:53–55; src/tasks/main/stacker.luau:156` |
| Configure Stickers (`sticker_stacker_open`) | wired | Modal and selection consumer exist; selection uses defined eligible types. | `src/ui_config_actions/library.luau:67–69; src/ui_modals/schema/stickers.luau:4; src/features/stickers.luau:40–49` |
| Auto Discard Stickers (`stacker_discard`) | wired | Separate irreversible branch with selected/unreserved/unplaced safeguards, confirmation tracking, and session disarming. Do not test by deleting valuables. | `src/tasks/main/stacker.luau:125–176; src/features/stickers.luau:80–105` |
| Configure Stickers (Discard) (`sticker_discard_open`) | wired | Modal exists; changing selected types disarms discard for fresh confirmation. | `src/ui_config_actions/library.luau:71–73; src/ui_modals/schema/stickers.luau:5; src/tasks/main/stacker.luau:164–170` |
| Auto Sticker Printer (`printer`) | partial | Handler exists; animation wait is not equivalent to confirmed inventory change. Selected egg order is not explicitly prioritized. | `src/tasks/main/toys.luau:63; src/features/toys.luau:100–110,122–130,301–315` |
| Egg Types (`printer_eggs`) | partial | Ten selected types are recognized; first eligible entry is returned rather than a user-visible priority order. | `src/features/toys.luau:100–110,301–315; src/tasks/main/toys.luau:245` |

### Dapper Bear Shop (7)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Buy Beequips (`dapper`) | stub | Task file contains only return nil; shared shop entry is commented out. | `src/tasks/main/dapper_shop.luau:1; src/tasks/main/toys.luau:68` |
| Allowed Slots (`dapper_slots`) | stub | Slider exists; no runtime consumer located. | `src/tasks/main/dapper_shop.luau:1; src/ui_schema/6.toys.luau:139` |
| Beequips To Buy (`bqs_buy_open`) | stub | Button defined but no callback or corresponding modal found. | `src/ui_schema/6.toys.luau:140; src/ui_config_actions/library.luau:1–82` |
| Auto Delete Beequips (`bq_del`) | stub | Toggle defined but no deletion handler found. | `src/tasks/main/dapper_shop.luau:1; src/ui_schema/6.toys.luau:142` |
| Configure Delete (`bqs_del_open`) | stub | Button defined but no callback or corresponding modal found. | `src/ui_schema/6.toys.luau:143; src/ui_config_actions/library.luau:1–82` |
| Show Real Potential (`bq_real_pot`) | stub | Switch defined; no presentation implementation linked to this setting. | `src/ui_schema/6.toys.luau:145; src/tasks/main/dapper_shop.luau:1` |
| Show Wax Predictor (`bq_wax_predictor`) | stub | Switch defined; no predictor implementation linked to this setting. | `src/ui_schema/6.toys.luau:146; src/tasks/main/dapper_shop.luau:1` |

### Materials (2)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Materials (`materials`) | partial | 13 materials wired, but local usage time is updated without confirming spend. Context-specific logic can still apply when global configuration is off; no session budget. | `src/tasks/farm/materials.luau:8–25; src/features/materials.luau:93–173` |
| Configure Materials (`materials_open`) | wired | Modal and 76 generated controls connected to shared material settings; all 13 types listed. | `src/ui_config_actions/library.luau:63–65; src/ui_modals/schema/materials.luau:13–40; src/ui_modals/materials.luau:21–119` |

### Nectar Condenser (2)

| Control | Status | Evidence / limitation | Source |
|---|---|---|---|
| Auto Nectar Condenser (`condenser`) | stub | Task file contains only return nil. | `src/tasks/main/nectar_condenser.luau:1; src/tasks/setup.luau:39` |
| Nectars (`condenser_nectars`) | stub | Selection UI and reset/undo exist; no consumer for condensation. | `src/tasks/main/nectar_condenser.luau:1; src/ui_schema/6.toys.luau:158` |

## Модальные окна и списки

- **Materials:** 13 типов: Gumdrops, Stinger, Enzymes, Glue, Oil, Snowflake, Blue Extract, Red Extract, Jelly Beans, Cloud Vial, Tropical Drink, Purple Potion, Super Smoothie. Для каждого — переключатель, Interval, Use After Interval. Для 12 типов по 3 условия пассивов (Pop Star, Scorching Star, Gummy Star); для Stinger одно Auto Star Saw. Итого 39 + 36 + 1 = **76** модальных параметров; исходники `src/ui_modals/schema/materials.luau:13–40`, соответствия `src/features/materials.luau:29–71,113–169`. Подключены к общему модулю; проблема подтверждения и бюджета относится ко всем.
- **Memory Match Item Blacklist:** динамические группы по пяти типам матчей, содержимое зависит от доступных исходных данных. Есть реальные модальные обработчики, сохранение, Reset All / Undo. Точное число динамических элементов без игры не подтверждено.
- **Stickers:** отдельные динамические allowlists stacker_stickers / discard_stickers; обе кнопки открывают соответствующие модальные окна, подтверждение расхода не является частью простого выбора.
- **Allowed Boosters:** Field Booster, Blue Field Booster, Red Field Booster, Loaded Dice, Smooth Dice, Field Dice, Glitter.
- **Printer Egg Types:** Basic, Silver, Gold, Diamond, Mythic, Star, Gifted Silver, Gifted Gold, Gifted Diamond, Gifted Mythic Egg.
- **Allowed Fields** в Gummy Beacon, Boosters и Winds, а также **Nectars** в Nectar Condenser — динамические списки; реализация самого элемента выбора не доказывает наличие игрового обработчика. В текущем коде Gummy Beacon и Nectar Condenser не потребляют эти данные.
- **Beequips To Buy / Configure Delete:** модуль и кнопочные привязки не найдены.

## Существующие тесты на этом SHA

Прочитаны статически; они не запускались в рамках этого аудита, и их сообщения PASS нельзя выдавать за результат текущего live-теста.

| Test file | What is present | What it does not prove |
|---|---|---|
| `boost_test.luau` | Synthetic boost field selection, expired/blocked fields, minimum/required machine conditions, dice/glitter options and caps, pending timeout. | Actual toy activation, spending or current game compatibility (toy/remote dependencies mocked). |
| `sticker_test.luau` | Mock sticker selection/protection, insufficient tickets, explicit opt-in, pending duplicate prevention, timeout disarm, discard controls, and Sticker Planter regression. | Actual donation, ticket consumption, deletion, or live compatibility. |
| `multiselect_test.luau` | Mock UI reset/undo and exact restoring of selections, including Boosters, Printer, Winds and Memory Match raw blacklists; policy checks for Gummy Beacon / Nectar Condenser controls. | Execution of the selected feature. |
| `quest_test.luau` | Objective-aware shrine amount and Memory Match selection cases with mocked dependencies. | Actual shrine donation or minigame completion. |

No dedicated tests found in tracked test files for shared toy cooldown/activation outcomes, seasonal collection, Memory Match live solving, Gummy Beacon, Dapper purchase/evaluation, Nectar Condenser, or confirmed material use. Other matching references to `materials`, `toys` and `stickers` in tests concern mocks/priority systems, not successful Toy activities.

## Локальные проверки

Run `node offline/toys/audit.test.js`. This validates the standalone source-status inventory, group counts, filtering, required factual notes, immutable source status, export summary and browser-global export. It does not recreate or invoke an executor or any game interface. No live confirmation, tool/spending automation, game assets, runtime build, or publication.
