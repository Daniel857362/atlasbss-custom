# Normal Mob Timers and Windy Bee

## Behavior
- Individual spawner timers retain the last server-confirmed kill in a shared in-memory table. Time is derived from the game's current spawner cooldown and corroborating timer label; visits and despawns never create a kill timestamp.
- The six Auto Kill category labels show the minimum for eligible fields, Ready if any confirmed ready spawn, Known min when only some timers are known, or Unavailable. Avoid Mobs and Aphid have no countdown; Aphid spawning is event-driven.
- Selected normal-mob and Mob quest actions share bounded 45-second per-spawner attempts and 180-second local retry backoff; these are distinct from the actual game cooldown.
- A dormant Windy target within horizontal jump range receives up to 12 grounded jumps with a bounded 30-second search and 45-second retry delay. The game itself decides whether the bee awakens.
- Windy loot retains the prior field after a confirmed kill, target removal or observed field change. Windy uses the unified Mob Loot task at global position #4, below graph/menu and RBC but above quests, combat and field farming. An initial 3-second admission window can extend to 6 seconds for delayed drops; observed eligible tokens are drained until confirmed collection/expiry or a 45-second safety deadline. Ordinary ability tokens are not collected as Windy loot. The game does not expose drop provenance in the existing token schema.
- The existing WarningDisk event and abnormal outward/airborne velocity are used for cautious local evasion and recovery. No Windy-specific wind-up signal or exact attack radius was established.

## Verification results

- Windy: 44/44 fixtures; normal mob timer engine: 43/43; Auto Kill labels: 16/16.
- Stickers: 35/35; petal/bloom priority: 239/239. All 16 local test/check scripts passed together.
- Normal and development bundles built; root script Luau compilation, generated markers, and git diff --check passed.

## Verification scope
Offline Luau fixtures exercise the real source task entry points with mocked world data. No Roblox session, real network game actions, account spending, or live attack timing were tested. A live acceptance pass should observe actual spawner IDs, dormant cloud activation, displacements, expiration, and field transitions.

Sources: [upstream spawner mapping PR #62](https://github.com/Chris12089/atlasbss/pull/62), [Cloud interaction](https://beeswarmsimulatorwiki.com/wiki/cloud/), [Wild Windy Bee](https://beeswarmsimulatorwiki.com/wiki/wild-windy-bee/). Game documentation is context, not a tested runtime contract.

## RU
Таймеры обычных мобов хранятся по идентификатору спавнера и не сбрасываются между задачами. В Auto Kill показывается минимум подтверждённых таймеров. Windy подходит к наблюдаемому облаку, ограниченно прыгает после приземления, собирает наблюдаемый лут прежнего поля до переключения задачи и избегает видимых опасных зон. После сильного отбрасывания персонаж ждёт безопасного восстановления; конкретный сигнал атаки не подтверждён в живой игре.
