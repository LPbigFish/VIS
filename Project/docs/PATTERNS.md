# Vzory

| Druh | Problém a umístění | Obrana |
| --- | --- | --- |
| GoF Strategy | Ao5/Bo3/Mo3 bez větvení v zápisu: `RankingStrategy.for_format/1`, `Strategies.AverageOfFive.calculate/1`, `BestOfThree.calculate/1`, `Strategies.MeanOfThree.calculate/1` | změnit formát kola (např. 6×6×6 s Mo3), ukázat `scoring_test.exs` |
| GoF Observer | změna výsledku obnoví čtení: `Events.broadcast/…`, `ResultsObserver.handle_info/2` | oprava pokusu, `results_observer_test.exs` |
| Domain Model | pravidla jsou v entitách (`Competition.publish_changeset/2`, `Registration.approve_changeset/2`, `Attempt.effective_time/1`) | ukázat čisté testy |
| Service Layer | autorizace/transakce v `CompetitionService`, `RegistrationService`, `ResultService`, `PublicationService` | LiveView volá kontext, ne SQL |
| Repository/query | Ecto `Repo` a pojmenované `*Query` moduly, bez generického CRUD wrapperu | dotaz leaderboardu |
| Cache-Aside | `ResultsCache.fetch/3`, verzované Cachex klíče | postup v `DEMO.md` |

Poslední čtyři jsou architektonické/datové vzory, ne GoF; SQLite zůstává zdrojem pravdy.
