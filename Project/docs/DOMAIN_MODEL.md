# Doménový model

`User` vlastní `Competition`; soutěž má katalogové `Discipline` přes `CompetitionDiscipline`, ta má `Round`. `Registration` uživatele má účasti `DisciplineParticipation`; průsečík účasti a kola je `RoundResult`, s `Attempt` a append-only `AttemptChange`. `RecorderAssignment` váže zapisovatele na kolo.

Stavy: soutěž `draft → published → running → closed`, přihláška `pending → approved|rejected`, kolo `scheduled → active → closed`; zápisy po finalizaci nejsou povoleny. DB FK/UNIQUE/CHECK i changesety brání křížení soutěží/disciplín, duplicitám, neplatným časům a prázdným důvodům; `RegistrationService.approve/2` při plné kapacitě uloží zamítnutí.

`Attempt.effective_time/1`, `RoundResult.recalculate/3` a `Ranking.rank/2` počítají pouze z pokusů. Ao5 vyžaduje pět pokusů, ořezává nejlepší/nejhorší; dvě neplatné jsou DNF. Bo3 bere nejlepší platný ze tří. Mo3 (6×6×6) je aritmetický průměr VŠECH tří pokusů bez ořezu, zaokrouhlený na setiny celočíselně; jakákoli DNF/DNS zneplatní průměr (všechny DNS = DNS). DNS nemá čas, DNF může mít ignorovaný čas; neúplný výsledek nemá pořadí. Strategie a příklady kryje `test/cubemeet/scoring_test.exs`, integritu `schema_integrity_test.exs`.
