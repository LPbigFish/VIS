# 6×6×6 / Mo3 — dokončeno, nezávislé PASS

- Zadání včetně použití Terra dokončeno. Konečný nezávislý verdikt: `verifier-M3-signoff.md`, M-R1–M-R6 a ovlivněné původní požadavky PASS, žádný povinný úkol nezůstává.
- Seed má šestou disciplínu `6×6×6 Cube`, puzzle `6x6x6`, formát `mean_of_three`; opakovaný seed ji neduplikuje a nemění existující výsledky.
- `Strategies.MeanOfThree` implementuje stejné `RankingStrategy` jako Ao5/Bo3. `for_format/1` volí strategii podle kola; služby nemají nový paralelní výpočet. GoF Strategy demonstrace je v `docs/PATTERNS.md` a `docs/DEMO.md`.
- Mo3: přesně tři efektivní časy, aritmetický průměr bez škrtání, penalizace zahrnuty, celočíselné zaokrouhlení na setiny; neúplné bez výsledku, DNF/DNS zneplatní průměr (všechny DNS → DNS). Např.7.50/8.00/8.50 → Mo3 8.00, best7.50.
- Formát/count3 podporují Ecto/SQLite, generování kola, Recorder, skutečný náhled, finalizace, veřejné výsledky i uložený JSON. Opraven také nalezený Bo3 souhrn, který nyní ukazuje best místo chybějícího průměru.
- Nová migrace zachovává původní data/FK/indexy/triggry/audit; ověřen upgrade naplněné DB, rollback při chybě, omezení formát/počet a čtvrtého pokusu, řízený downgrade i opakování po chybějícím zápisu verze.
- Čerstvé nezávislé kontroly: `mix format --check-formatted`, `mix compile --warnings-as-errors`,20cílených a274celých testů bez chyb; navíc nezávislé connectedBo3/Ao5 probes.
- Reálný nezávislý Mo3 průchod přes připojené LiveView na desktopu i390px: výběr seednuté6×6, vytvoření/publikace, přihlášení/schválení/pověření/start,3pokusy, průměr/náhled, publikace, veřejné výsledky, skutečný uložený/stáhnutý JSON; previewverze9→final10, mean800cs/best750cs a shodné bajty souboru/downloadu. Evidence `/tmp/opencode/verifier-m3f/`; poslední testy `/tmp/opencode/verifier-m3c1/check.log`.
- MCP Playwright/Webtools nebyly dostupné; použit existující Playwright klient + Nix Chromium, nehlášeno jako MCP PASS. Po neovlivňující Bo3 opravě nebyl celý Mo3 browser opakován; nový souhrn má přímé connected regresní testy.
- Výsledný `lib`:69souborů/8149fyzických řádků. Bez nových závislostí/frameworku, bez commitu/pushe; původní migrace, staging, tooling a pracovní DB beze změny.

## Použití na vlastní databázi
Nejprve záloha zamýšlené SQLite databáze; poté v určeném prostředí:
`nix develop -c bash -c 'mix ecto.migrate && mix run priv/repo/seeds.exs'`
Případně explicitně nastavte své `DATABASE_PATH` a `EXPORT_DIR`. Pracovní DB nebyla automaticky migrována ani reseedována.
Limit: schema commit předchází zápisu Ecto migration version. Ověřený populated replay je bezpečný pro testovaný scénář, ne neomezený důkaz všech pádů; po přerušení ověřte schéma/verzi. Downgrade odmítne existujícíMo3data místo jejich tichého smazání.
