# Architektura

CubeMeet je jeden OTP modular monolit: `CubeMeetWeb` (router, LiveView a exportní download) volá čtyři kontexty `Accounts`, `Competitions`, `Registrations`, `Results`; ty koordinují služby a Repo. Čisté entity a scoring (`Competition`, `Registration`, `Attempt`, `RoundResult`, `Ranking`) nemají závislost na HTTP ani Cachex. Směr je Web → context/service → Repo/infrastruktura; nikdy obráceně.

`CubeMeet.Application` supervisuje one-for-one `Repo`, `CubeMeet.PubSub`, Cachex `:results_cache`, `ResultsObserver` a Endpoint. SQLite je autorita: WAL, foreign keys, busy timeout a IMMEDIATE transakce (`CubeMeet.Repo.immediate_transaction/2`). Služby po commitu publikují přes `Infrastructure.Events`; `ResultsObserver` obnovuje verzované read-modely. `ResultsCache.fetch/3` je cache-aside: výpadek cache čte SQLite, cache nerozhoduje o oprávnění ani kapacitě.

`Results.Export` sestaví whitelistovaný snapshot do JSON a atomicky jej uloží; download pouze čte existující soubor. Analytika navrhovala PostgreSQL/ETS a budoucí HEEx; zadání zvolilo SQLite/Cachex a LiveView. Přechod na PostgreSQL znamená ponechat kontexty a Ecto dotazy, změnit adapter/migrace a znovu ověřit IMMEDIATE/SQLite-specific triggry a souběh. Testy: `results_cache_test.exs`, `results_observer_test.exs`, `registration_concurrency_test.exs`, `publication_race_test.exs`.
