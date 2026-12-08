# CubeMeet – implementační plán (VIS, backend)

> **Historický záznam:** starší sekce včetně API instrukcí jsou zachovány pro
> historii a byly nahrazeny aktuálním LiveView průchodem v `README.md`,
> `docs/DEMO.md` a nejnovějším dodatkem tohoto plánu.

> **Autoritativní specifikace:** `.opencode/work/assignment.md` (kompletní zadání, kapitoly 1–26).
> Tento dokument plánuje a eviduje skutečný stav implementace. Stavy položek:
> **plánováno → implementováno → ověřeno**. Nikdy se zde nedeklaruje úspěch, který nebyl skutečně ověřen.

| Fáze | Obsah | Stav |
| --- | --- | --- |
| 1 | Bootstrap (Phoenix bez UI, Nix, SQLite, supervision tree) | implementováno (T2) |
| 2 | Datový model (Ecto schemas, migrace, constrainty, seedy) | implementováno (T2; opravy integrity F2/F3/F6/F7 v T2C) |
| 3 | Accounts (uživatelé, autentizace, tokeny, oprávnění) | implementováno (T2/T2C); AM3 úklid auth proveden (T2D) — demo uživatelé bez hesel/tokenů |
| 4 | Competitions (koncept, disciplíny, kola, publikace; UC01, UC06) | implementováno (T3) |
| 5 | Registrations (přihlášky, účasti, schvalování, kapacita; UC02, UC03, UC07) | implementováno (T3) |
| 6 | Scoring a Results (kola, pověření, pokusy, audit, Strategy; UC04, UC08, UC09, UC11) | implementováno (T4) |
| 7 | Infrastruktura výsledků (Cachex, Cache-Aside, PubSub, Observer; UC10) | implementováno a nezávisle ověřeno (T5) |
| 8 | Publikace výsledků (úplnost, náhled, optimistická verze; UC05) | implementováno a nezávisle ověřeno (T5B) |
| 9 | Integrace (JSON API, E2E, souběžnost, demo skript, dokumentace) | implementováno; závěrečné celkové ověření následuje po T7B |
| 10 | UI (LiveView, ui_stitch; UC01/UC04/UC06/UC10) | implementováno (T8/T9); závěrečné celkové ověření následuje po T7B |

---

## 1. Zjištění o repozitáři a analytických artefaktech

### 1.1 Stav repozitáře (před zahájením implementace)

Zjištěno příkazy `git status`, `git ls-files`, `ls` (HEAD `580a728`, větev `main`, 30. 11. 2026):

- **Aplikační kód neexistuje** — žádné `mix.exs`, `lib/`, `priv/`, `test/`, migrace ani UI.
- Sledované soubory jsou jen vývojové tooling: `Project/AGENTS.md`, `Project/README.md`,
  `Project/flake.nix`, `Project/flake.lock`, `Project/opencode.json` (staged additions — zachovat).
- Nestaged odstranění uživatele: `cv1.md`, `diagrams/Untitled.png` v kořeni repozitáře
  (rodičovský adresář `VIS/`). **Nikdy neobnovovat** — čteno výhradně z git objektů do `/tmp/opencode/`.
- Nestaged soubory uživatele: `.envrc`, `.gitignore`, `.opencode/` (workflow a skills) — zachovat.

### 1.2 Dostupné analytické artefakty a jejich obsah

| Artefakt | Jak získán | Obsah |
| --- | --- | --- |
| `cv1.md` (smazaný, čten z `git show HEAD:cv1.md`) | read-only kopie do `/tmp/opencode/` | Vize projektu: CO/JAK/KDE/KDO/KDY/PROČ. Data: soutěže, soutěžící, disciplíny, kola, pokusy, časy, výsledky, penalizace/DNF. Role: soutěžící, rozhodčí, zapisovatel, organizátor. |
| `VIS1.pptx`–`VIS5.pptx` (rodičovský adresář) | rozbalení `ppt/slides/*.xml` a `ppt/media/*` do `/tmp/opencode/` | Prezentace projektu (novější přepisují starší; VIS5 ze 24. 11. 2026 je nejúplnější). |
| `VIS5` slidy 1–8 | text XML | Vize shodná s `cv1.md`. |
| `VIS5` slidy 9–16 (`image7.png`, `image9`, `image15`, `image16`, `image10`, `image13`) | obrazové extrakty | **Use case diagram** (UC01–UC11, aktéři, «include» UC04/UC05→UC11, «extend» UC09→UC04) — identický se smazaným `diagrams/Untitled.png`. **Diagramy aktivit UC01–UC05** — ve všech bodech konzistentní se specifikací (UC01: chyba → ponechat koncept; UC03: kontrola kapacity, zamítnutí s důvodem; UC04: validace → pokus+audit → přepočet; UC05: úplnost → kontrola verze → uzavření). |
| `VIS5` slidy 17–19 (`image12.png`, `image11.png`) | obrazové extrakty | **ER diagram ve dvou částech** (viz §1.3). |
| `VIS5` slidy 20–21 | text XML | Odhad objemu dat (Uživatel 1 000, Soutěž 100, Pokus 30 000, Kolo 300, Výsledek kola 6 000, Účast 2 500) a read/write zátěže — podpůrný podklad pro cachování, ne funkcí požadavek. |
| `VIS5` slidy 22 | text XML | Původní technický návrh: backend Phoenix + **ETS tabulky**, frontend **Heex**, databáze **PostgreSQL**. |
| `VIS5` slidy 24–27 (`image14.png` atd.) | obrazové extrakty | **Návrh UI** (Google Stitch styl): portál „CubeMeet“, katalog soutěží s filtry, kapacitami, termíny registrace, stavy (probíhá/ukončeno), Moje přihlášky, výsledky. Realizuje jej samostatný UI agent; backend musí připravit API. |
| `VIS5` slidy 29–30 (`image17.png`) | obrazový extrakt | **Doménový model (UML class diagram)**: `Competition.publish()`, `Registration.approve()`, `DisciplineParticipation.isApproved()`, `Round.canRecord()/rankResults()`, `RoundResult.addAttempt()/recalculate(strategy)`, `Attempt.effectiveTime()`; kompozice RoundResult→0..5×Attempt. |

> **Poznámka (AM4, 20261130-simplify):** řádek „VIS5 slidy 24–27“ — věta *„Realizuje jej samostatný UI agent“* je **superseded**; UI vzniká v tomto projektu jako fáze 10 (konflikt K12). Aktuální návrh je v `ui_stitch/` (READ-ONLY exporty; DESIGN.md = `cubemeet_precision_engine/DESIGN.md`).

### 1.3 Entity a vztahy z analytického ER diagramu

Část A (soutěže a přihlášky, UC01–UC03):

- `UŽIVATEL(userId, name, email unique, passwordHash, oprávnění zakládat soutěže)`
- `SOUTĚŽ(competitionId, name, location, startsAt, endsAt, capacity, registrationDeadline, status, dataVersion, publishedAt)` — uživatel „pořádá“ 1:0..N
- `PŘIHLÁŠKA(registrationId, submittedAt, status, rejectionReason, decidedAt)` — soutěž „přijímá“ 1:0..N, uživatel 1:0..N
- `ÚČAST V DISCIPLINĚ(participationId, /registrationStatus odvozený)` — přihláška 1:1..N
- `DISCIPLÍNA SOUTĚŽE(competitionDisciplineId)` — vazba soutěž 1:0..N na `DISCIPLÍNA(disciplineId, name, puzzleType, scoringMethod)`

Část B (kola, výsledky a odpovědnost, UC04–UC05):

- `KOLO(roundId, number, name, status, format, attemptCount, scheduledStart)` — disciplína soutěže 1:0..N
- `VÝSLEDEK KOLA(resultId, /bestTime, /average, /ranking, /resultStatus, calculationVersion)` — účast 1:0..N, kolo 1:0..N
- `POKUS(attemptId, attemptNumber 1–5, time, penalty, status OK/DNF/DNS)` — kompozice 1:0..5
- `ZMĚNA POKUSU(changeId, changedAt, changeType, reason, previousValues, newValues)` — pokus 1:1..N, „založení i každá oprava“, provedl uživatel
- `POVĚŘENÍ ZAPISOVATELE(assignmentId, assignedAt, isActive)` — kolo 1:0..N, uživatel 1

Tato struktura je **v úplné shodě se specifikací §7** (mapování názvů: UŽIVATEL→`users`, SOUTĚŽ→`competitions`, PŘIHLÁŠKA→`registrations`, ÚČAST→`discipline_participations`, DISCIPLÍNA SOUTĚŽE→`competition_disciplines`, KOLO→`rounds`, VÝSLEDEK KOLA→`round_results`, POKUS→`attempts`, ZMĚNA POKUSU→`attempt_changes`, POVĚŘENÍ→`recorder_assignments`).

### 1.4 Limity zjišťování (přesně doloženo)

- Smazaný soubor `diagrams/Untitled.png` **není ER diagram**, nýbrž **use case diagram** (obrazově identický s VIS5/slide10 `image7.png`). ER diagram je však k dispozici v prezentacích VIS3–VIS5 (slidy 17–19) a je v plné míře použit v §1.3 — limit tedy nebrání implementaci.
- Z vizionářské části není doložena podrobná data slovníku (typy polí), ani stavové automaty jako samostatné diagramy — převzaty z textu specifikace §7, který je autoritativní.
- Prezentace VIS1–VIS5 nebyly konzultovány s autorem; jejich „originální“ rozhodnutí má nižší váhu než současná specifikace (viz konflikty níže).

## 2. Konflikty mezi analytikou a současnou specifikací (a rozhodnutí)

Specifikace je explicitně vyvíjeným požadavkem; analytika se mapuje, nesmaže se potichu.

| # | Analytika (starší) | Současná specifikace (autoritativní) | Rozhodnutí |
| --- | --- | --- | --- |
| K1 | PostgreSQL | SQLite přes `ecto_sqlite3`; specifikace označuje SQLite za zjednodušenou demonstrační náhradu PostgreSQL | SQLite; přenositelné Ecto dotazy; migrace k budoucímu přechodu na PG zdokumentovány v `ARCHITECTURE.md` |
| K2 | „ETS tables (Elixir)“ | Cache výhradně přes **Cachex**, přímé ETS zakázáno | Cachex read models s verzovanými klíči |
| K3 | Frontend Heex | V této fázi bez UI; JSON API; LiveView/HEEx pouze jako budoucí možnost | Pouze JSON API; aplikační služby navrženy pro přímé volání z budoucích LiveViews |
| K4 | Role „rozhodčí“ (dohlíží na pokusy) | Aktéři jsou soutěžící, organizátor, zapisovatel | Rozhodčí se nemodeluje; vizuální dohled není softwarová funkce. Zapisovatel přebírá evidenci |
| K5 | „Určení postupujících do dalšího kola“ | Model musí umožnit více kol, ale **automatický postup není v MVP** | Model vícekolný, postup implementován nebude; zdokumentováno v `DOMAIN_MODEL.md` |
| K6 | Pokus: `attemptNumber 1–5`, kompozice 0..5 | Počet pokusů určuje **formát kola** (`average_of_five`=5, `best_of_three`=3) | Validace počtu z formátu kola, ne fixní 1–5 |
| K7 | UC05 jednotný („Uzavřít soutěž a zveřejnit výsledky“) | Rozdělen na `prepare_publication` a `confirm_publication` s optimistickou verzí | Rozdělení dle specifikace; náhled je samostatná read-only operace |
| K8 | Zátěžové odhady (30 000 pokusů, stovky souběžných čtenářů) | Demonstrace na SQLite s cache | Odhady uvést v `ARCHITECTURE.md` jako výchozí podklad pro TTL/limit cache; nepřebírat jako SLA |
| K9 | UI návrh obsahuje navíc: fulltextové hledání, filtry lokality, notifikace, „čekací listina“, sledování soutěže | Backend specifikace tyto funkce nemá (bez čekací listiny i bez notifikací) | Nejsou součástí backend MVP; UI agent je realizuje jen tehdy, pokud vznikne požadavek a rozšíření API; zdokumentováno jako limit |
| K10 | Diagram: «extend» mezi UC06 a UC02, směr v renderu nejednoznačný | UC06 samostatný veřejný prohlížení; UC02 samostatné přihlášení | Obě operace nezávislé veřejné čtení/zápis dle specifikace; na backend nemá vliv |
| K11 | Specifikace §16/§17 (původní znění): email+heslo, bcrypt, Bearer tokeny s expirací/revokací, `/api/auth/*` | **Dodatek AM3 (20261130-simplify):** žádná autentizační mechanika — identita z seedovaných demo uživatelů, aktuální aktér volen explicitně (přepínač v UI / `actor` parametr či hlavička API; demo-only, zdokumentováno); business autorizace (`can_organize`, vlastnictví, aktivní pověření zapisovatele, pending-only přechody) zůstává v aplikačních službách | Auth kód, `BearerAuth` plug, `/api/auth/*` a auth testy odstraňuje T2D; F1/F4/F6 z V2 se tím stávají moot rozsahem (viz progress.md) |
| K12 | Specifikace §3 (původní znění): „V této fázi neimplementuj UI…“ + §1.2 „samostatný UI agent“ | **Dodatek AM4 (20261130-simplify):** UI je ve scope tohoto projektu jako LiveView dle `ui_stitch/` (DESIGN.md = `cubemeet_precision_engine`) | Supersedes K3 a původní §3 zákaz UI; nová fáze 10 (T8/T9), viz §10 a §8 (bez Node buildu) |

Řádky K11–K12 přidal dodatek zadání (20261130-simplify); „autoritativní“ je zde dodatek, nikoli původní kapitola specifikace uvedená v levém sloupci.

## 3. Architektonická rozhodnutí (plánovací vstupy R2/R3)

- **Vrstvený modulární monolit**, jedna OTP aplikace `CubeMeet` + `CubeMeetWeb`, žádný umbrella.
- **Čtyři veřejné kontexty:** `CubeMeet.Accounts`, `CubeMeet.Competitions`, `CubeMeet.Registrations`, `CubeMeet.Results`.
- **Doménová vrstva:** čisté funkce nad structy (Ecto schemas jako doménové entity), bez HTTP/Cachex/PubSub/SQL závislostí — `Competition.publish/2`, `Registration.approve/2`, `Round.can_record?/1`, `Attempt.effective_time/1`, `RoundResult.recalculate/2`, `Ranking.rank/2`.
- **Aplikační služby** pro netriviální operace: `CompetitionService`, `RegistrationService`, `ResultService` — načítání entit, autorizace, `Ecto.Multi` transakce, publikace událostí až po commitu.
- **Strategy (GoF):** behaviour `CubeMeet.Results.RankingStrategy` s implementacemi `AverageOfFive` a `BestOfThree`, výběr podle `round.format`; duplicity scoring logiky mezi formáty se nedovolí.
- **Observer (GoF):** Phoenix PubSub, eventy `competition_published`, `registration_submitted`, `registration_decided`, `round_started`, `round_closed`, `attempt_recorded`, `attempt_corrected`, `results_updated`, `competition_closed`; topic'y `competition:<id>`, `round:<id>`, `user:<id>`; supervised `ResultsObserver` obnovuje leaderboard cache.
- **Cache-Aside:** modul `CubeMeet.Infrastructure.ResultsCache` nad veřejným Cachex API; verzované klíče `{:round_leaderboard, round_id, data_version}`, `{:competition_results, competition_id, data_version}`; TTL ~60 s, limit velikosti; verze se vždy ověří v konzistentním DB snapshotu; cache není nikdy zdrojem rozhodování (oprávnění, kapacita, úplnost).
- **Repository:** `CubeMeet.Repo`; opakované dotazy v pojmenovaných query modulech (např. `CubeMeet.Results.Queries`); žádný generický wrapper.
- **Identita (AM3, nahrazuje původní bullet o autentizaci):** žádná registrace/hesla/bcrypt/tokeny — seedovaní demo uživatelé; aktuální aktér se volí explicitně (přepínač v UI, `actor` parametr/hlavička v API; demo-only, zdokumentováno). Business autorizace zůstává v aplikačních službách: `can_organize`, vlastnictví soutěže/přihlášky, aktivní pověření zapisovatele, pending-only přechody (tabulka oprávnění §16 bez auth řádků).
- **Chybový model:** `{:ok, _} | {:error, reason}`; doménové chyby dle §18; changesety pro validační chyby; JSON obálka `{"error":{"code","message"}}`; mapování 400/401/403/404/409/422/500; žádné stacktraces klientovi.
- **Zakázaná rozšíření** (§3 specifikace; UI od AM4 ve scope jako fáze 10 — LiveView/HEEx/CSS povoleny dle §8): žádné UI/HTML/HEEx/CSS/JS mimo fázi 10, žádné mikro­služby, Redis, brokery, přímé ETS, event sourcing, CQRS, platby, timery, WCA API.

## 4. Datový model a integrita (plánovací vstupy R6/R7)

### 4.1 Tabulky a constrainty

Vše dle specifikace §7–§8. Databáze je poslední ochranou integrity:

- **FK** na všech vazbách; **NOT NULL** na povinných polích; **UNIQUE** na `users.email` (normalizace lower/trim v changesetu), `competition_disciplines(competition_id, discipline_id)`, `registrations(competition_id, user_id)`, `discipline_participations(registration_id, competition_discipline_id)`, `round_results(round_id, discipline_participation_id)`, `attempts(round_result_id, attempt_number)`, pověření kola/uživatele napříč **všemi řádky** (i neaktivními — deaktivace je stavová změna, nikoli mazání).
- **CHECK** (SQLite podporuje; ověřit DSL uzamčeného ecto_sql/ecto_sqlite3 — viz §8): `capacity > 0`, `starts_at < ends_at`, `registration_deadline <= starts_at`, `time_cs IS NULL OR time_cs > 0`, `penalty_seconds IN (0, 2)`, enumy stavů, `status = 'dns' ⇒ time_cs IS NULL`.
- **Indexy** dle §8: `registrations(competition_id, status)`, `competitions(organizer_id, status)`, `rounds(competition_discipline_id)`, `round_results(round_id)`, `attempts(round_result_id)`, `attempt_changes(attempt_id, changed_at)`, `recorder_assignments(round_id, user_id)`.

### 4.2 Konzistence napříč soutěží/přihláškou/disciplínou/kolem/výsledkem na DB úrovni

Nekonzistentní vazbu nelze vyjádřit jednoduchým FK; plán používá **kompozitní cizí klíče** se vzorem „mostní tabulka nese párový klíč“:

1. `competition_disciplines`: `UNIQUE(id, competition_id)`.
2. `rounds` má sloupce `competition_discipline_id` + `competition_id` s FK `(competition_discipline_id, competition_id)` → krok 1 ⇒ kolo nemůže patřit disciplíně jiné soutěže.
3. `registrations`: `UNIQUE(id, competition_id)`; `discipline_participations` nese `competition_id` s FK `(registration_id, competition_id)` a `(competition_discipline_id, competition_id)` ⇒ účast je vždy ze stejné soutěže jako přihláška i disciplína.
4. `round_results` nese `competition_discipline_id` s FK `(discipline_participation_id, competition_discipline_id)` a `(round_id, competition_discipline_id)` ⇒ výsledek nemůže míchat účast a kolo různých disciplín.
5. `attempts` → `round_results` jednoduchým FK (nadřazená konzistence už drží); `recorder_assignments(round_id, user_id)` jednoduchými FK.

Changesety tyto přechody validují srozumitelnou chybou; DB constraint je poslední záruka. Stav účasti se nikdy neduplikuje (`discipline_participations.registration_status` je vždy odvozený join přes `registration_id`).

### 4.3 Audit append-only

`attempt_changes` bez update/delete cest v kódu; navíc migrací na SQLite:

```sql
CREATE TRIGGER attempt_changes_no_update BEFORE UPDATE ON attempt_changes
BEGIN SELECT RAISE(ABORT, 'attempt_changes is append-only'); END;
CREATE TRIGGER attempt_changes_no_delete BEFORE DELETE ON attempt_changes
BEGIN SELECT RAISE(ABORT, 'attempt_changes is append-only'); END;
```

`previous_values`/`new_values` jako Ecto `:map` (JSON serializace adaptéru), `change_type IN ('created','corrected')`. Není to event sourcing.

## 5. Transakce, souběžnost a SQLite (plánovací vstupy R22)

- **WAL režim** a `busy_timeout` nastavit v konfiguraci adaptéru; možnost `IMMEDIATE` transakcí **ověřit proti uzamčené verzi `ecto_sqlite3`/`exqlite`** (config `:journal_mode`, `:busy_timeout`, `:transaction_mode` — ověřit skutečné názvy opcí v dokumentaci/zdrojích při T2). Pokud adaptér IMMEDIATE neumožňuje konfiguraci, použije se bounded retry celé transakce a omezení se zdokumentuje.
- Všechny netriviální operace v jedné transakci (`Ecto.Multi`): zápis pokusu = pokus + audit + přepočet výsledku + přepočet pořadí + `data_version` increment; schválení přihlášky = podmíněný stavový update + kapacitní kontrola; zahájení kola = vytvoření `RoundResult` pro všechny schválené účastníky + změna stavu kola (+ uzavření registrací, vyřízení zbylých pending); publikace = verze + úplnost + finální pořadí + `closed` + čas publikace.
- **`data_version` increment atomicky** SQL výrazem `UPDATE competitions SET data_version = data_version + 1 WHERE id = ?` (nikoli read-modify-write v aplikaci) — v SQLite WAL povoluje jediného zapisovatele, takže neexistuje lost-update; čtenáři neblokují.
- **Check-then-write** se provádí uvnitř jedné (pokud adaptér dovolí, IMMEDIATE) transakce; SQLite serializuje zapisovatele, takže „poslední volné místo“ nelze obsadit dvakrát. `SELECT FOR UPDATE` se nepoužívá (neexistuje v SQLite). Na `SQLITE_BUSY` se celá idempotentně opakovatelná transakce omezeně zopakuje, jinak explicitní chyba; konflikty se nezakrývají.
- **Optimistická publikace:** `confirm_publication` porovná `expected_version` uvnitř transakce; změna dat po náhledu → `{:error, :stale_version}`; neúplné výsledky soutěž ponechají otevřenou.
- **Cache invalidace a PubSub publikace vždy až po commitu**; chyba cache nikdy nerollbackne uložená data; opožděný přepočet s verzí starší než aktuální nepřepíše čerstvý read model (verzované klíče).

> **Stav po T2:** konfigurace `default_transaction_mode: :immediate` + helper `CubeMeet.Repo.immediate_transaction/2` jsou v aplikaci; runtime prokázáno, že kolize BEGIN IMMEDIATE na dvou spojeních skončí explicitním `database is locked` (Exqlite.Error) po vyčerpání `busy_timeout` 5000 ms a že transakce držitele zůstane commitnutá, zatímco přerušená práce se neuloží. Bounded retry celé transakce přidávají jednotlivé aplikační služby od fáze 5.

## 6. JSON API a chybové mapování

Endpointy dle §17 specifikace **po dodatku AM3** (20261130-simplify): žádné `/api/auth/*`; `GET /api/me` vrací aktuálního demo aktéra; aktér se předává explicitně (`actor` parametr/hlavička, demo-only), nikdy z tokenu. Zůstávají `/api/me*`, `/api/competitions*`, `/api/registrations*`, `/api/rounds/*`, `/api/round-results/:id/attempts`, `/api/attempts/:id`, publikační endpointy. Controllery pouze: parsování vstupu, identifikace aktéra z explicitního parametru/hlavičky, volání kontextů, serializace, mapování chyb na HTTP. Chybová obálka `{"error":{"code","message"}}` nezměněna. Detailní smlouva requestů/odpovědí v `docs/API.md` (fáze 6/9).

## 7. Testovací strategie

- **Unit (ExUnit):** stavové přechody soutěže/přihlášky, validace pokusu, efektivní čas, penalizace, Ao5/Bo3, DNF/DNS, nekompletní výsledky, sdílené pořadí `1,2,2,4`, výběr strategie. **Povinná tabulka šesti výpočetních případů** ze specifikace §19 (6,7,8,9,10→8; 6,7,8,9,DNF→8; 6,7,8,DNF,DNF→DNF; 6,7,8,9→nekompletní; 6s+2s→8s; Bo3 6,7,DNF→6).
- **Integrace:** úspěšný i neúspěšný scénář pro UC01–UC05; všech 17 povinných scénářů §19 včetně rollbacku po chybě, zamítnutí zápisu do uzavřené soutěže a zamítnutí zastaralé verze.
- **Souběžnost:** skutečně **nezávislá DB spojení** (ne jediné sandbox spojení) — dva souběžné požadavky na poslední volné místo, dva zápisy téhož pokusu, zápis/oprava vs. potvrzení publikace. Implementace: tagované testy s vlastními spojeními na testovací SQLite (WAL), invarianty asertovány po souběhu.
- **Cache/PubSub:** miss/hit, invalidace po změně, obnova, nepoužití zastaralé verze, restart cache, izolace událostí mezi testy.
- **API:** autorizace demo aktérů (AM3: auth/token testy zanikají spolu s auth kódem v T2D), formáty, mapování chyb, hlavní E2E scénář; žádné externí služby.
- **UI (LiveView, fáze 10):** journey testy na každou obrazovku dle `ui_stitch/` (katalog, organizátorský wizard, zápis pokusů desktop + mobil, přepínač demo aktéra) — connected LiveView proces, reálné interakce a stav po akci; navíc Playwright spot-checky v reálném prohlížeči nad spuštěnou aplikací.
- Po každé fázi: `mix format --check-formatted`, `mix compile --warnings-as-errors`, cílené `mix test <path>`, na konci fází celé `mix test`.

## 8. Závislosti a verze k ověření (bez vymyšlených tvrzení)

Runtime prostředí (ověřeno v současném shellu): Elixir **1.18.6**, OTP **28** (erts-16.4), Mix 1.18.6, Nix 2.34.9 — **nativně na aarch64-linux** (skutečný hostitel: Apple M1; ověřeno nezávisle `uname -m`, `nix eval builtins.currentSystem`, `nix config show`). Skutečné spuštění shellu i nástrojů je tedy prokázáno na ARM; o architektuře x86_64 existuje pouze evaluace derivace, nikoli ověřené spuštění.

| Dependence | Uzamčená verze (mix.lock, T2) | Ověření při fázi 1–3 |
| --- | --- | --- |
| `phoenix` | 1.8.17 (bandit 1.15.0) | generátor s `--database sqlite3 --no-html …`; kompilace i smoke GET OK |
| `ecto` / `ecto_sql` | 3.14.3 / 3.14.0 | kompozitní FK i CHECK v explicitním SQL migrace; DSL netřeba |
| `ecto_sqlite3` (+ `exqlite`) | 0.26.0 / 0.43.0 | **ověřeno ze zdrojů uzamčené verze**: volby `:journal_mode` (default i tak `:wal`), `:foreign_keys :on` (default), `:busy_timeout` (default 2000, nastaveno 5000; nastavuje se NIF `Sqlite3.set_busy_timeout`, nikoli PRAGMA — proto `PRAGMA busy_timeout` vrací 0), `:default_transaction_mode :immediate` + volba `mode: :immediate` u `Repo.transaction/2` (dokonce doporučuje helper `immediate_transaction`). NIF sestaven gcc/make/pkg-config v shellu. Runtime: `PRAGMA journal_mode` → `wal`, `PRAGMA foreign_keys` → 1, FK-violating insert odmítnut, konkurenční BEGIN IMMEDIATE → explicitní `database is locked` |
| `cachex` | 4.1.1 | spuštěn v supervision tree (`name: :results_cache`); API pro ResultsCache až fáze 7 |
| `phoenix_pubsub` | 2.4.1 | spuštěn jako `CubeMeet.PubSub` |
| `jason` | 1.4.5 | JSON knihovna Phoenixu |
| `bcrypt_elixir` | 3.3.2 (comeonin 5.3) | **AM3: odstraněno v T2D** (z `mix.exs` i `mix.lock`; transitive `comeonin` vyřazeno, `elixir_make` zůstává pro `exqlite`) |
| `phoenix_live_view` | dle uzamčeného Phoenixu 1.8 (přesnou verzi potvrdí T8 v mix.lock) | UI dle AM4: adaptace Stitch markupu → HEEx + jeden vendored stylesheet odvozený z exportů `ui_stitch/`; přesná volba se zdokumentuje při T8; **žádný Node build** v default devShellu, žádná nová frontend toolchain |
| `phx_new` (archív) | 1.8.17 | pouze dev bootstrap, v mix.lock aplikace není |
| `jq` | nixpkgs (default devShell) | pro `scripts/demo.sh` fáze 9 |

Vše uzamčeno v `mix.lock`. DNS cluster z generátoru odstraněn (nepotřebný). Žádná jiná závislost nepřidána.

## 9. Nix vývojové prostředí (plánovací vstupy R4) a konflikt s existujícím toolingem

Existující `flake.nix` má default devShell s OpenCode, Node 24, Chromium, PostgreSQL a pomocníky `phoenix-db-*` — **v rozporu se zadáním §4** (minimální default shell bez PostgreSQL/Node/Docker).

Rozhodnutí (dokumentované odchylky od staršího `AGENTS.md`/`README.md`):

1. **Default devShell** = pouze: Erlang/OTP + Elixir (shodný `beam` package set), `sqlite`, `git`, `curl`, `stdenv.cc`, `gnumake`, `pkg-config`, `jq`. Bez PostgreSQL, Node, Chromium, Docker, bez hardcoded `/nix/store` cest. Mix/Hex state zůstává lokální (`.nix/`), shell žádné instalace nedělá.
2. **Volitelný `devShells.<system>.tools`** zachová dosavadní agentní tooling (opencode, chromium, node, postgres helpery) tak, aby workflow OpenCode fungoval dál bez oprav daemonů. Různé pracovní postupy se výslovně zmíní v README při fázi 1.
3. `flake.lock` se vygeneruje a verzujte (uživatel výslovně žádá commit — od provedení se odhlásí k orchestrátorovi, builder se nezavazuje k git commitům).
4. Ověření: `nix flake check --no-build path:.` a `nix eval` pro `x86_64-linux` i `aarch64-linux`. Evaluace ≠ spuštění: skutečné spuštění se deklaruje jen pro architekturu, na které reálně proběhlo — zde nativně aarch64-linux; x86_64 zůstává evaluací, dokud není k dispozici reálný x86 běh (nebude se vymýšlet). Fáze 1 spustí `mix deps.get`, `mix ecto.setup`, `mix test`, `mix phx.server` z `nix develop` (nativní spuštění na ARM hostiteli) a vytvoří mix aliasy (`setup`, `demo` apod.).
5. SQLite data lokálně (např. `.data/`), ignorovaná v gitu; PostgreSQL helpery se pro CubeMeet nepoužívají.

## 10. Podrobné fáze (1–10)

Každá fáze má výstupy, kontrolu a stav. Fáze se aktualizují podle skutečného stavu.

### Fáze 1 — Bootstrap
- Výstupy: `flake.nix`/`flake.lock` (minimální default + tools shell), Phoenix projekt bez UI v kořeni `Project/`, config dev/test, `Repo`, supervision tree (`Repo`, `PubSub`, Cachex, `ResultsObserver` placeholder jen tehdy, když existuje co poslouchat — jinak až fáze 7, `Endpoint`), test infrastruktura (DataCase), mix aliasy.
- Kontrola: `nix flake check --no-build path:.` obě architektury (eval), `mix deps.get`, `mix ecto.setup`, `mix test`, `mix compile --warnings-as-errors`, `mix format --check-formatted`, spuštění `mix phx.server` + smoke GET.
- Stav: **implementováno (T2, 30. 11. 2026).** Generátor `mix phx.new cubemeet --module CubeMeet --database sqlite3 --no-html --no-assets --no-gettext --no-mailer --no-dashboard` (phx_new 1.8.17, do `/tmp` a zkopírováno, AGENTS/README/flake zachovány). Default devShell = BEAM (Elixir 1.18.6/OTP 28), sqlite, git, curl, jq, stdenv.cc, gnumake, pkg-config; volitelný `devShells.tools` zachovává opencode/node/chromium/postgres helpery (odchylka od historického AGENTS/README zdokumentována). Supervision tree: `CubeMeetWeb.Telemetry → CubeMeet.Repo → Ecto.Migrator → Phoenix.PubSub → Cachex (name: :results_cache) → CubeMeetWeb.Endpoint`, `:one_for_one`, supervisor pojmenovaný `CubeMeet.Supervisor`; `ResultsObserver` přibude ve fázi 7 s reálným chováním. DNS cluster odstraněn (nepotřebný). Smoke GET `/api/health` → 200. Evaluace obou derivací (default i tools, x86_64 i aarch64) OK; reálné spuštění prokázáno nativně na aarch64.

### Fáze 2 — Datový model
- Výstupy: Ecto schemas + migrace všech 11 tabulek dle §4 tohoto plánu (constrainty, kompozitní FK, indexy, append-only triggre), seed disciplín (5 dle katalogu), zárodek seed skriptu s relativními daty.
- Kontrola: `mix ecto.reset` od nuly, testy constraintů (duplicita, cizí klíče, CHECK), `mix test`.
- Stav: **implementováno (T2).** Jedna migrace `20261130120000_create_cubemeet_schema` v explicitním SQL (SQLite vyžaduje kompozitní FK/CHECK v definici tabulky; zdokumentováno v moduledoc migrace). Kompozitní FK dle návrhu §4.2: unikátní páry `(id, competition_id)` na `competition_disciplines` a `registrations`, `(id, competition_discipline_id)` na `rounds` a `discipline_participations`; `recorder_assignments` unikátní `(round_id, user_id)` přes VŠECHNY řádky (i neaktivní); `attempt_changes` append-only přes `RAISE(ABORT)` triggre + CHECK `corrected ⇒ reason`. CHECKy: kapacita > 0, pořadí dat, formát↔počet pokusů (Ao5=5/Bo3=3), penalty ∈ {0,2}, `ok ⇒ time_cs > 0`, `dns ⇒ time_cs NULL`, `rejected ⇒ reason`. Schemas pro všech 11 entit (`lib/cubemeet/{accounts,competitions,registrations,results}/*.ex`) s `Ecto.Enum` stavy; changesety jen tam, kde už existuje chování (`User`, `Attempt.effective_time`, `Competition.draft_changeset`). Seed: katalog 5 disciplín, idempotentní (`ON CONFLICT DO NOTHING`), produkční guard; demo uživatelé/soutěže až fáze 9. DB testy (`test/cubemeet/schema_integrity_test.exs`) ověřují reálnými inserty: platný řetěz prochází, zkřížené vazby (kolo↔soutěž, účast↔soutěž, výsledek↔disciplína) i duplicity a CHECK porušení končí `Ecto.ConstraintError`, audit UPDATE/DELETE končí `Exqlite.Error append-only`. `mix ecto.rollback`/`migrate`/`reset` ověřeny; prázdná DB od nuly → 13 tabulek (12 doménových + schema_migrations), 5 disciplín.
- **Opravy T2C (po V2 FAIL):** migrace `20261130140000_foundation_integrity_corrections` doplňuje (bez rebuildu tabulek — bezpečný upgrade i pro již existující T2 databáze): triggre tvaru pokusů (`time_cs` typeof integer > 0 / NULL jen pro `dns`; `attempt_number` a `penalty_seconds` typeof integer; číslo pokusu ≤ `rounds.attempt_count` při INSERT i UPDATE včetně přeřazení), ochranu auditu proti `INSERT OR REPLACE` (BEFORE INSERT guard na existující id — implicitní DELETE z REPLACE nechodzi triggre při vypnutých `recursive_triggers`), povinné `user_tokens.expires_at`, neliterální blank důvody (mezery/taby/newliny) u zamítnutých přihlášek i oprav pokusů a kanonický unikátní index `users (lower(trim(email)))` jako poslední obranu normalizace emailu. Autentizační dotaz tokenu fail-closed na chybějící expiraci; bcrypt hranice hesla byte-based (NUL zakázán, 8–72 bajtů) při registraci i loginu; `registration_deadline <= starts_at` inkluzivně.
- **Opravy T2D (po V2 FAIL, presné počty dle F12):** historická tvrzení z builder-T2C-1 se přesně upřesňují (staré reporty se nepřepisují): migrace T2C přidala **14 triggrů** (celkem **16** = 2 původní append-only + 14), ne „12/14“; soubory `password_boundaries`/`token_expiry_boundary` měly po **7 testech**, ne po 8 (celkem 72 testů bylo správně); „13 tabulek (12 doménových)“ znamenalo **11 doménových tabulek + `user_tokens` + `schema_migrations`**. Po AM3 úklidu (T2D) má čerstvá DB **12 tabulek (11 doménových + `schema_migrations`)** a **18 triggrů** (2 původní + 14 z T2C − 2 token + 2 nahrazené časové + 2 rodičovské F3 + 2 emailové F6). Migrace `20261130160000_auth_removal_and_attempt_guards`: odstraní `user_tokens` a `users.hashed_password` (AM3; preflight blokuje upgrade dokud existují tokenové řádky **nebo neprázdné `hashed_password` hodnoty** (F13, oprava z V2D) — žádné tiché mazání přihlašovacích dat; hlášeny jen id a počty, nikdy hodnoty hashů, s instrukcí k explicitnímu archivování a vyřazení), opraví tvar DNF dle §11 (F9: DNF může mít NULL nebo kladný celočíselný čas, ignorovaný při výpočtu; `ok` vyžaduje kladný integer, `dns` jen NULL), chrání invariant čísla pokusu i při změně rodiče (F3: zmenšení `rounds.attempt_count` i přeřazení `round_results.round_id` se odmítne, pokud by zůstalo číslo pokusu > počet pokusů kola) a vynucuje printable-ASCII email politiku na DB hranici (F6; demo-only, bez email loginu). Preflight (F10) před změnami identifikuje řádky porušující přežívající invarianty (tabulka + id) a upgrade s chybou zablokuje; transakce ponechá data i verzi beze změny. Durable izolované upgrade regrese (F14, oprava z V2D) běží běžným `mix test` v `test/cubemeet/migration_upgrade_test.exs` přes test-only `CubeMeet.MigrationRepo` na dočasných SQLite souborech: čerstvá cesta, platné plné upgrady z 120000 i 140000 (prázdné legacy přihlašovací údaje, DNF s/bez času použitelný) a každá blokovaná třída preflightu (čas/číslo/rodič pokusu, blank důvody, email, token i hash) s assert na nezměněnou verzi i řádky.

### Fáze 3 — Accounts
- Výstupy: `users`, `user_tokens`, hashování hesel, registrace/login/logout, Bearer autentizace plug, expirace/revokace, `can_organize`, identita aktéra.
- Kontrola: unit testy tokenů/expirací, integrační testy auth endpointů, test zamítnutí neautentizovaného přístupu.
- Stav: **implementováno (T2/T2C); AM3 úklid proveden v T2D (30. 11. 2026).** Historický T2/T2C popis autentizace (bcrypt, tokeny, `BearerAuth`, `/api/auth/*`) zůstává níže jako záznam zrušeného rozsahu: po dodatku AM3 žádná registrace/hesla/bcrypt/tokeny neexistují — `bcrypt_elixir` + `comeonin` odstraněny z `mix.exs`/`mix.lock`, smazány `lib/cubemeet/accounts/user_token.ex` a `lib/cubemeet_web/plugs/bearer_auth.ex` (plug neměl žádné volání v routeru), `user_tokens` a `users.hashed_password` odstraněny migrací `20261130160000` (historické migrace se ne přepisují). Nový `CubeMeet.Accounts` (demo-only, **nikoli produkčně bezpečná identita**): `create_user/1` (trusted provisioning — jediná cesta k vytvoření uživatele i `can_organize`; žádná veřejná self-registrace), `list_users/0` (přepínač demo aktérů), `get_user!/1` (výběr aktéra vždy vrátí reálný DB záznam — odeslaná oprávnění se nikdy nevěří), `get_user_by_email/1`, `serialize_user/1` (jen `id/name/email/can_organize`). Uživatel zůstává doménový záznam dle §7.1: jméno, normalizovaný unikátní email (trim+downcase; **podporovaná demo politika: printable-ASCII** — bez email loginu jsou Unicode adresy mimo policy, vynuceno i na DB hranici triggre), `can_organize` pro neslučitelné schopnosti zůstává. Původní T2 text: `bcrypt_elixir` 3.3.2 (NIF sestaven v Nix shellu). `CubeMeet.Accounts`: `register_user/1` (veřejná; `can_organize` záměrně necastuje — samo-povýšení nemožné), `create_user/1` (trusted provisioning/seeds — jediná cesta k `can_organize`), `authenticate_user/2` (normalizace emailu, konstantní neprůhlednost neexistence účtu přes `no_user_verify/0`), `generate_login_token/1` (neprůhledný 32B token, uložen pouze SHA-256 hash s `expires_at`, platnost 14 dní), `authenticate_token/1` (hash+context+expiry lookup; unknown/revoked/expired nedistinguishable `:invalid_token`), `revoke_token/1` (idempotentní logout), `serialize_user/1` (nikdy hash/token). `CubeMeetWeb.Plugs.BearerAuth`: identita výhradně z `Authorization: Bearer`, ostatní 401 JSON obálka `{error:{code,message}}` + halt. Testy: registrace/validace/duplicita emailu bez ohledu na velikost písmen, login, expirace, revokace, poškozený token, uložení hashe, bezpečná serializace, plug 401/200 — 40 ExUnit testů celkem. **T2D testy:** auth-only soubory (password 7, token-expiry 7, bearer plug 4) smazány; `accounts_test` přepracován na provisioning/výběr aktérů (9 testů: neznámé id → `Ecto.NoResultsError`, `can_organize` jen z DB záznamu); **54 testů celkem (0 failures)**.

### Fáze 4 — Competitions
- Výstupy: `Competitions` kontext + `CompetitionService`, doménové přechody `draft→published`, vytváření disciplín/kol dle konfigurace, validace (kapacita, termíny, deadline, existence disciplín), UC01, veřejný katalog UC06 (filtr, stránkování, bez konceptů).
- Kontrola: unit testy přechodů, integrační úspěch/zamítnutí publikace, test vlastnictví.
- Stav: **implementováno (T3, 30. 11. 2026).** Přesné §9 signatury `Competitions.create_competition(actor, attrs)`, `update_draft(actor, competition_id, attrs)`, `publish_competition(actor, competition_id)` delegují na `CompetitionService` — každá mutace v jedné IMMEDIATE transakci (`Repo.immediate_transaction/2`); `Repo` (chráněný soubor) zůstal beze změny, mapování `SQLITE_BUSY → {:error, :database_busy}` je lokální pomocník v každé službě. Ověřená Ecto sémantika (deps/ecto repo.ex): transakce s funkcí zabalí návrat do `{:ok, _}` a `{:error, _}` z funkce NEROLLBACKuje — služby proto na `{:error, reason}` volají `Repo.rollback(reason)`. `create`/`update_draft` přijímají volitelné `discipline_ids` (katalogová id, validace existence; atomická náhrada vazeb, chybné id nezanechá částečné zápisy). `publish` validuje vlastníka + `can_organize`, kompletnost konfigurace (čisté `Competition.publish_changeset/2`) a ≥1 disciplínu, pro každou nabízenou disciplínu vytvoří finální kolo (formát/`attempt_count` dle disciplíny, `number: 1`, „Finále“, `scheduled`), atomicky zvýší `data_version` (`update_all inc`, čtení nové hodnoty) a po commitu broadcastuje `:competition_published` (`lib/cubemeet/infrastructure/events.ex`, best-effort). Selhání nechá koncept beze změny. UC06 čtení: `list_public_competitions/1` (filtr jen veřejných stavů `published/running/closed`, jinak `{:error, :invalid_status}`; default bez konceptů; stránkování default 20/max 100; volná kapacita = capacity − approved přes left join), `get_public_competition/1` (detail s disciplínami a volnou kapacitou; koncepty `:not_found`), `list_own_drafts/1`. Čisté doménové funkce v `Competition`: `draft?/1`, `publish_changeset/2`, `registration_open?/2`, `free_capacity/2`. Testy: `test/cubemeet/competitions_test.exs` (21 testů). **Oprava T3C (po V3 FAIL):** demo aktér se v každé operaci řeší podle zaslaného id přes nové `Accounts.get_actor/1` (jedna autorizovaná pomocná funkce): rozhodující jsou uložená pole/právy řádku, `can_organize`/jméno/email z volání se ignorují, přepnutí na jiný existující id je záměrný demo výběr, neznámé/smazané id → `:not_found`, zkomolený výběr → `:invalid_actor`; úspěšná editace konceptu (pole i disciplíny) zvyšuje `data_version` přesně jednou atomicky v transakci a vrací novou verzi, selhání nechá verzi beze změny.

### Fáze 5 — Registrations
- Výstupy: `Registrations` + `RegistrationService`, atomic submit (přihláška + účasti), schvalování/zamítání s kapacitní kontrolou, zrušení vlastníkem, eventy `registration_*`, seed fixtures přihlášek.
- Kontrola: integrační scénáře UC02/UC03/UC07, konkurenční test posledního místa (samostatná spojení).
- Stav: **implementováno (T3, 30. 11. 2026).** Přesné §9 signatury `Registrations.submit_registration(actor, competition_id, discipline_ids)`, `approve_registration(actor, registration_id)`, `reject_registration(actor, registration_id, reason)`, dále `cancel_registration/2` (UC07) a čtení `list_competition_registrations/2` (jen vlastník soutěže), `list_user_registrations/1`. `RegistrationService`: každá operace jedna IMMEDIATE transakce; kontrola okna/duplicit/kapacity/pending přechodů vždy z čerstvých DB dotazů uvnitř transakce (žádná cache); draft soutěž je veřejně `:not_found`, po deadlinu/ne publikovaná `:registration_closed`; duplicitní je jakákoli předchozí přihláška včetně rejected/cancelled (UNIQUE index jako záloha); `discipline_ids` jsou nabízená id téže soutěže (neprázdné, jinak `:invalid_disciplines`, cizí id nezanechá zápis); kapacita: `capacity − approved` (pending nerezervuje), plná → `:competition_full`. Schválení při plné kapacitě perzistuje `rejected` s povinným důvodem („Kapacita soutěže je již naplněná“) a `decided_at`; zamítnutí vyžaduje neprázdný důvod (čistý `Registration.reject_changeset/3`, DB CHECK/trigger jako záloha); přechody pending→approved/rejected a pending/approved→cancelled jsou čisté changesety v `Registration`. Každá mutace atomicky zvýší `data_version` soutěže (`Competitions.bump_data_version/1`, delegace na CompetitionService) a po commitu broadcastuje `:registration_submitted` / `:registration_decided` / `:registration_cancelled` na topicích `competition:<id>` i `user:<id>`. Zrušení schválené přihlášky uvolní kapacitu (approved počet je odvozený, čistý přepočet). Konkurence: `test/cubemeet/registration_concurrency_test.exs` — dva souběžné `approve` posledního volného místa na DVĚ skutečně nezávislé spojení (dynamická instance `CubeMeet.Repo`, pool_size 2, WAL, busy_timeout 5000, IMMEDIATE, dočasná SQLite na disku, žádný SQL Sandbox): přesně jedno approved, druhé rejected s důvodem (nebo explicitní `{:error, :database_busy}` vhodné k bezpečnému opakování), invarianty asertovány po souběhu. Testy: `test/cubemeet/registrations_test.exs` (19, včetně čistých přechodů); celý suite 106/0. **Oprava T3C (po V3 FAIL):** totéž canonical actor řešení ve všech mutacích i čteních; souběhový test posledního místa má ready/release bariéru — dva workeri drží DVĚ ověřeně odlišná spojení z normálního poolu (temp-table důkaz na spojení) dříve, než se pustí — a běží přes veřejné služby; přibyl test vynuceného částečného zápisu (izolovaný test-constraint na dočasné DB) dokazující úplný rollback bez zbytku dat/zvýšení verze/bez události a pozitivní event test čtoucí committed `data_version` z nezávislého spojení.

### Fáze 6 — Scoring a Results
- Výstupy: pověření zapisovatelů, start/uzavření/znovuotevření kola (UC08), `Results.record_attempt` (UC04) a `correct_attempt` (UC09) s auditním záznamem, čisté strategie Ao5/Bo3 (UC11), `Ranking.rank/2` se sdíleným pořadím, atomický `data_version` increment.
- Kontrola: povinná výpočetní tabulka §19, integrační scénáře pokusů/oprav/rollbacků, konkurenční testy duplicitního pokusu.
- Stav: **implementováno (T4, 30. 11. 2026).** Čistý scoring bez Repo/cache/PubSub: typed behaviour `Results.RankingStrategy` (`calculate/1`, `ranking_key/1`) + statická mapa `for_format/1` (`average_of_five → Strategies.AverageOfFive`, `best_of_three → Strategies.BestOfThree`, žádný registry proces); Ao5: přesně 5, trim nejlepší+nejhorší, střední 3, celočíselné zaokrouhlení `div(2*sum+3, 6)` (exact .5 nelze), nevalidní pokusy (DNF s naměřeným časem ignorovaným, DNS bez času) hůř než platné — 1 lze otrimovat, ≥2 → DNF, 5×DNS → `:dns`; Bo3: přesně 3, nejlepší platný, jinak DNF/:dns; méně pokusů → `{:error, :incomplete}` → `:pending`/`:in_progress` (nikdy DNF). `Attempt.effective_time/1` (čas + penalizace 0/2), `RoundResult.recalculate/3` odvozuje best/average/status, `Ranking.rank/2`: validní sdíleně 1,2,2,4 podle klíče strategie (průměr→single, resp. single), nevalidní za validními (seřazené podle best single, sdílené — zdokumentované demo pravidlo), nekompletní bez pořadí (`nil`). UC08 přes facade `Competitions.start_round/2 / close_round/2 / reopen_round/2 / assign_recorder/3 / revoke_recorder/3` (RoundService, jedna IMMEDIATE transakce): start = vlastník + kolo `:scheduled` + soutěž není closed + žádné pending registrace (musí být vyřízeny dříve) + `RoundResult` pro každého schváleného účastníka disciplíny + kolo `:active` + soutěž `:running` (tím se registrace uzavírají — submit vyžaduje `:published`) + verze; close jen když všechna výsledka rozhodnutá (`:round_incomplete` jinak); reopen closed kola před finálním uzavřením soutěže (`:competition_closed` jinak), vše s verzí a eventy `:round_started`/`:round_closed`/`:round_reopened` po commitu (nový topic `round:<id>`). Pověření: vlastník-only, UNIQUE `(round_id, user_id)` napříč řádky — revoke je deaktivace, re-assign reaktivuje tentýž řádek; pověření nezakládá organizátorská práva a naopak (testy oběma směry). UC04/UC09 přes `Results.record_attempt/3` a `Results.correct_attempt/4` (ResultService, jedna IMMEDIATE transakce): canonical aktér (`Accounts.get_actor/1`) + AKTIVNÍ pověření pro toto kolo (organizátor jinde nezapisuje), kolo `:active`, soutěž `:running`, schválená účast, validace tvaru (ok⇒kladný celočíselný čas, dnf volitelný ignorovaný, dns bez času, penalizace 0/2, číslo ≤ attempt_count kola, DB triggre jako záloha), bez přepisu (`:attempt_exists` + UNIQUE), korekce in-place se stejnou identitou (attrs nemohou měnit `attempt_number`), audit before/after (`AttemptChange`, korekce s povinným neprázdným důvodem, append-only), přepočet+přeřazení celého kola, atomický `data_version` bump, jeden commit; po commitu `:attempt_recorded`/`:attempt_corrected` (round topic) + `:results_updated` (competition topic) s id/version, bez audit map. Důkazy: `test/cubemeet/scoring_test.exs` (19 čistých), `results_test.exs` (17 integračních), `attempt_concurrency_test.exs` (3): duplicate-attempt závod na dvou držených nezávislých checkoutech (bariéra + temp-table důkaz odlišnosti, přesně 1 vítěz, druhý `:attempt_exists`/`:database_busy`, právě jeden pokus+audit, verze přesně +1) a vynucená chyba auditu po reálných early-writes (izolovaný test-index) → úplný rollback bez události; pozitivní event ověřen proti committed verzi z nezávislého spojení. **Oprava T4C (po V4 FAIL):** start kola povolen jen v publikovaném/probíhajícím stavu soutěže — draft vrací `:competition_not_open` dříve, než cokoli zapíše (kolo/záznamy/verze beze změny, nula událostí), běžící soutěž spustí další kolo; close vyžaduje rozhodnutý výsledek pro KAŽDÉO očekávaného schváleného účastníka disciplíny (chybějící i nedokončený výsledek → `:round_incomplete` beze změny stavu/verze/bez události; prázdná očekávání se stále zavírají); **T4D:** shoda se ověřuje po identitě účasti (`RoundQuery.undecided_expected_results/2`, left join přes `discipline_participation_id`) — rozhodnutý výsledek zamítnutého účastníka nikdy nenahradí chybějící výsledek očekávaného účastníka, rovnost celkových počtů nestačí; kontrola duplicit běží po Ecto cast normalizaci čísla (řetězec „1“ ≡ 1 → ohraničená `{:error, :attempt_exists}`, žádná výjimka ani permisivní konverze, DB UNIQUE zůstává zálohou) a nevalidní čísla zůstávají validačními chybami.

### Fáze 7 — Infrastruktura výsledků
- Výstupy: `ResultsCache` (Cache-Aside, verzované klíče, TTL, limit), eventy PubSub, supervised `ResultsObserver` obnovující leaderboard, veřejné čtení UC10 (průběžné vs. finální).
- Kontrola: cache testy miss/hit/invalidace/obnova/restart/stará verze, test observeru.
- Stav: **částečně implementováno (T5A, 1. 12. 2026) — kernel hotov, veřejné čtení UC10 bude dokončeno ve T5B.** `Infrastructure.ResultsCache`: Cache-Aside přes supervised Cachex 4.1.1 (žádné přímé ETS), klíče verzované `results:<scope>:<id>:v<version>` — obsah pod verzí V je neměnný (SQLite single-writer, verze roste atomicky s mutací), takže zpožděná/zastaralá práce se nikdy neprezentuje jako aktuální; TTL 60 s a velikostní limit 1000 z konfigurace (`config :cubemeet, :results_cache`), limit vynucen `Cachex.prune/2` (LRW — Cachex 4.x nemá volbu `:limit`); výpadek cache → fallback do SQLite (nikdy nezmění výsledek operace), zápisy best-effort (selhání nelze převést na rollback). `Infrastructure.ResultsObserver`: jeden sdílený supervised GenServer (žádné per-entity procesy) po interním topiku `results_observer` (`Events.broadcast_observer/2`), po eventech přebuduje dotčené round/competition snímky z AKTUÁLNÍ DB verze; selhání přebudování jsou logována a spolknuta (nikdy nerozbijí committed operaci ani supervisor child); `ResultsObserver.sync/1` čeká na zpracování fronty (testy/ukončení). Supervision pořadí: Repo → PubSub → Cachex → ResultsObserver → Endpoint. After-commit hooks (invalidace před eventy) v result_service (record/correct), round_service (start/close/reopen) a competition_service (publish); registration_service hook nemá — žádný cached read model nezávisí na registracích (kapacity/rozhodnutí nikdy z cache, zdokumentováno). Změny po commitu nemohou změnit návratovou hodnotu. Kontrola: `results_cache_test.exs` (7) miss/hit/invalidace+refill/stará verze/restart/outage/size bound; `results_observer_test.exs` (3) rebuild z aktuální verze, zpožděná stará událost, best-effort; focused 10/0, celý suite 172/0.

### Fáze 8 — Publikace výsledků
- Výstupy: `Results.prepare_publication` (úplnost, chybějící pokusy, náhled, `data_version`), `Results.confirm_publication` (optimistická verze, finální pořadí, `closed`, čas publikace), chyby `:stale_version`/`:round_incomplete`/`:invalid_version`.
- Kontrola: integrační scénáře §19 (neúplné, zastaralá verze, úspěšná publikace), souběh zápis vs. potvrzení.
- Stav: **implementováno (T5B, 1. 12. 2026).** UC05: `prepare_publication/2` — pouze vlastník, konzistentní snapshot bez zápisu; očekávané výsledky z schválených participací (chybějící ÚPLNÉ výsledky), chybějící pokusy, neuzavřená kola; náhled PŘEPČÍTÁN z pokusů v paměti přes `RoundResult.recalculate` + čisté `Ranking` (nikdy nezastaralá uložená pole), plochý `{:ok, preview}` s `data_version` a `ready_to_publish`. `confirm_publication/3` — jedna IMMEDIATE transakce: uložený vlastník, kladná celočíselná verze (jinak `:invalid_version`) atomicky proti fresh řádku (`:stale_version`), kompletnost z SQLite (nikdy z cache, `:round_incomplete` — včetně struktury: každá KONFIGUROVANá discipline binding musí mít alespoň jedno kolo, jinak preview `missing_rounds` a publikace se odmítne; více kol na disciplínu je v pořádku), přepočet+persiste odvozených polí a finálního pořadí z POKUSŮ (sdílený pure engine, UC11), `closed` + `results_published_at` + jedna atomická verze, fresh návrat; po commitu invalidace cache a `:competition_closed` (observer + soutěžní topik). Po finálním uzavření žádné zápisy. UC10: fasádní čtení `round_leaderboard`/`competition_results`/`user_results` — DTO jen veřejná pole (bez e-mailu/schopností/auditu), `final` jen po uzavření, koncepty neexistují veřejně (`:not_found`), chybějící řádky `:not_found`, cache-aside hit/miss/invalidace/refill koherentní. Důkazy: 16 nových testů — pozitivní/negativní UC05/10, DNF/DNS/ Remisy, no-write preview, stale po mutation, chybějící pokus/celek výsledek, guardy verzí/aktérů, race record-vs-confirm na dvou held connections (bariéra ready/release), konzistentní snapshot loader pod reálným interleave (deferred read tx + souběžný commit, WAL), post-early-write rollback (test-scoped unique index na odhozené DB). Testy UC05/10 běží na odhozené WAL SQLite DB s dynamickým Repo (vzor attempt_concurrency) — žádné sandbox/konkurenční konflikty, žádné zápisy do pracovních DB. Focused 27/0 (včetně 11 kernel), celý suite 189/0.

### Fáze 9 — Integrace a dokončení
- Výstupy: kompletní JSON API dle §17 (bez `/api/auth/*` dle AM3), chybové mapování, E2E testy, konkurenční testy, reprodukovatelné seed data (organizátor, zapisovatel, ≥4 soutěžící, nepověřený uživatel; koncept/otevřená/probíhající/uzavřená soutěž), `scripts/demo.sh` (17 kroků §21, cache demonstrace přes IEx/diagnostiku, nonzero exit při chybě), česká dokumentace (README, ARCHITECTURE, DOMAIN_MODEL, USE_CASES, PATTERNS, API, DEMO) s přesnými odkazy na moduly/funkce/testy, finální report.
- Kontrola: `mix format --check-formatted`, `mix compile --warnings-as-errors`, celé `mix test`, inicializace DB od nuly, spuštění aplikace (nativně na aarch64 hostiteli), seed, celý demo scénář přes HTTP, Nix eval obou architektur; srovnání DoD §25.
- Stav: **částečně implementováno (T6, 1. 12. 2026) — JSON API hotovo; E2E/demo/seed v T7.** Všechny §17 endpointy kromě `/api/auth/*` přes tenkou web vrstvu (`CubeMeetWeb.Router`, 8 kontrolerů + `FallbackController`): `actor_id` konvence (dotaz/tělo, uložená data rozhodují, žádná auth mechanika, chybějící/vadný výběr → 400, neexistující id → 404), whitelisty DTO v `CubeMeetWeb.DTO` (bez e-mailu mimo `/api/me`, bez auditu/schopností), chybový model §18 (`FallbackController` + `ErrorJSON` envelope, `400/403/404/409/422/500`, žádné 401/interní detaily), endpoint přepisuje `call/2` (defoverridable) tak, že i parser/ne-router chyby vrací JSON envelope (`debug_errors: false` v dev, server-side log). Nové kontextové READe: `Competitions.list_disciplines/list_rounds/get_own_competition`, `Results.round_results` (zdroj round-result/attempt id pro další HTTP krok), `Results.attempt_history` (autorizace vlastník-NEBO-aktivní-zapisovatel-kola v kontextu, `AttemptQuery`). Testy: `test/cubemeet_web/controllers/api_flow_test.exs` (5 testů — kompletní UC01→UC05 tok přes HTTP, cancel/reject, forge-injektace vs. záměrný přepínač, pipeline chyby) na odhozené WAL DB s dynamickým Repo (vzor T5); `ErrorJSONTest` aktualizovaný orákulum. Focused web 9/0, celý suite 197/0. Česká dokumentace `docs/API.md` (konvence aktéra, všechny cesty, chyby, curl průchod). **T7A (1. 12. 2026): seed (`DemoSeed` — 7 identit bez hesel, 5 disciplín, closed+nova sada koncept/otevřená/probíhající, bezpečné opakování), `scripts/demo.sh` (17 kroků §21, fail-fast, unikátní soutěž běhu, live ověřeno 2× během), `DATABASE_PATH` neprod override v `runtime.exs`, README/DEMO.md (CZ) + live cache důkaz. **T7AC (1. 12. 2026, oprava verifier-demo-1):** veřejné status filtry `published/running/closed` funkční (`Params.public_status` — jen whitelistovaná řetězce na existující atomy, nevalidní/vnořené → 422; live TCP i API regressie se stavovými fixturami), cache diagnostika v DEMO.md nahrazena bezpečnou stejně-VM IEx procedurou bez distribučního uzlu/pevného cookie (starý postup označen zastaralým), kauzální cache důkaz (miss→store, hit bez nového loader volání, invalidace+observer refill) přes `:erlang.trace_pattern` na reálném loaderu, `DemoSeed.guard!` odmítá produkci vždy (bez CUBEMET_SEED bypassu) + denial test.

### Fáze 10 — UI (LiveView, ui_stitch)
- Výstupy: LiveView obrazovky dle `ui_stitch/` (READ-ONLY exporty; DESIGN.md = `cubemeet_precision_engine/DESIGN.md`). Mapování obrazovek:
  - procházení soutěží (`cubemeet_proch_zen_sout/`) → veřejný portál UC06/UC10 (katalog soutěží + výsledky, hlavička 64px, max 1280px);
  - vytvoření nové soutěže (`cubemeet_vytvo_en_nov_sout_e_a02/`) → UC01 organizátorský wizard v admin layoutu (250px sidebar, sticky sub-header 56px);
  - zápis výsledků pokus 1–3 (`cubemeet_z_pis_v_sledk_pokus_1..3/`) → UC04 zapisovatel desktop (tabulka, time input + segmentové přepínače OK/+2/DNF/DNS);
  - mobilní zápis pokusu (`cubemeet_mobiln_z_pis_pokus/`) → UC04 mobil (<768px).
- Design system (DESIGN.md): barvy (primary `#2563EB`, live/violet `#7C3AED`, status palettes), Geist/Inter s povinným `tabular-nums lining-nums`, české status badges (Čeká na schválení / Schválena / Zamítnuta / Probíhající / Uzavřena), leaderboard se škrtnutými trimmed časy u Ao5, stepper, modaly 480px.
- **Přepínač demo uživatele v hlavičce** (nahrazuje login dle AM3): seedovaní aktéři, explicitní volba identity.
- Markup: adaptace Stitch HTML → HEEx + jeden vendored stylesheet odvozený z exportů; bez Node buildu (viz §8). LiveViews volají kontexty přímo (žádný interní HTTP na vlastní aplikaci).
- Sekvence: **po fázi 8, souběžně / před fází 9 demo** (fáze 10 nezablokuje API/demo fáze 9, jen s nimi proplývá).
- Kontrola: journey testy (každá obrazovka, connected proces) + Playwright spot-checky (viz §7).
- Stav: plánováno (T8 veřejný portál + organizátor; T9 zapisovatel desktop+mobil + plné demo).
- Aktualizace T8 (20261203): veřejný portál + organizátorská konzole implementovány (6 LiveView, `priv/static/assets` + lokální fonty, žádný Node build); frontend JS je UMD build z nainstalovaných `phoenix`/`phoenix_live_view` balíčků, test parser `lazy_html`. Detaily v `docs/` a README (spuštění bez změn: `mix ecto.setup` + `mix phx.server`). T9 zapisovatel zůstává plánovaný.
- Aktualizace T9 (20261204, AM5 demo tempo): jeden responzivní zapisovač `RecorderLive` (`/zapis`, UC04/09/10) — desktop tabulka + inline editor, mobil karty + velké pole s nativní desetinnou klávesnicí (`inputmode="decimal"`, bez vlastní klávesnice), violet aktivní stav, OK/+2/DNF/DNS, povinný důvod opravy + skutečný audit, živý PubSub refresh, průběžné/finální odlišení. Vstupy časy přes striktní `Presentation.parse_time_cs/1` (celá čísla v setinách, bez floatů). Reachabilita: nav „Zápis pokusů“ (portál + konzole), odkaz z kola ve správě. Psané testy: parser tabulka + focused LV (modifikátory, nevalidní/duplicitní, oprava+audit, stráže, live refresh). AM5 úspory: bez WCA ID/stanic/skupin/online claimů, bez aproximace Ao5, bez tabů filtrů/hledání/keypadu — detaily v builder-T9-1.md.

## 11. Rizika a otevřené otázky

| Riziko | Opatření |
| --- | --- |
| ~~`ecto_sqlite3` nemusí konfigurovatelně podporovat IMMEDIATE transakce~~ | **Vyřešeno v T2:** uzamčený ecto_sqlite3 0.26 podporuje `mode: :immediate` i `:default_transaction_mode :immediate` (nastaveno globálně); runtime ověřeno (explicitní `database is locked` při kolizi, žádné prolnutí transakcí). Následuje bounded retry/evidenční chyba ve fázích 5–8 |
| Generátor `phx.new` může mít jinou sadu příznaků bez UI | **Vyřešeno v T2:** `--database sqlite3 --no-html --no-assets --no-gettext --no-mailer --no-dashboard --no-agents-md` |
| CHECK/kompozitní FK DSL v ecto_sqlite3 | **Vyřešeno v T2:** migrace v explicitním SQL (SQLite to vyžaduje pro kompozitní FK); přenositelnost na PG zdokumentována v migraci/ARCHITECTURE.md (fáze 9) |
| `bcrypt_elixir` build v Nix | **Vyřešeno v T2:** NIF sestaví gcc/make z default devShellu bez dalších závislostí |
| x86_64 zatím pouze eval — skutečné spuštění (shell i nástroje) je prokázáno nativně jen na aarch64-linux; x86 runner nebyl vytvořen | Evaluaci i spuštění vždy deklarovat odděleně (požadavek §4 specifikace); pokud se objeví reálný x86 běh, ověřit teprve tehdy |
| Změny zadání v průběhu (vyvíjená specifikace) | Plán je living document; konflikty se přidávají do §2, nikdo nepřepisuje historii |

## 12. Dodatek — zjednodušení workflow, zrušení auth, UI ve scope (AM1–AM4, 20261130-simplify)

- **AM1 workflow:** AGENTS.md + `.opencode/prompts/{orchestrator,builder,verifier}.md` zjednodušeny (menší ceremonie; verifier na významných milnících + finále; menší dodatek lze evidovat pouze jako záznam v progress.md bez samostatného handoffu; bounded reads/reports/prompty kvůli tokenům).
- **AM2 ponytail:** každý agent (orchestrator, builder, verifier) povinně načítá a aplikuje `ponytail`.
- **AM3 (K11):** autentizační mechanika ze §16/§17 zrušena — identita = seedovaní demo uživatelé s explicitním aktérem (UI přepínač / API `actor` parametr, demo-only zdokumentováno); bcrypt/tokeny/`/api/auth/*` odstraní T2D; **business autorizace zůstává** (`can_organize`, vlastnictví, pověření zapisovatele, pending-only přechody).
- **AM4 (K12):** UI je ve scope tohoto projektu — nová **fáze 10** (T8/T9) dle `ui_stitch/` a DESIGN.md; K3 a původní §3 zákaz UI tímto superseded (historie zůstává, viz poznámka §1.2).
- Historie plánu se nepřepisuje: staré statusy/popisy/nálezy zůstávají; dodatek přidáván jako řádky K11–K12, poznámky „AM3/AM4“, fáze 10 a tato sekce. Jediné úpravy „živých“ položek: stavová buňka fáze 3 a přehledová tabulka nahoře.

## 13. Aktuální zjednodušení LiveView (20261208)

- REST API a jeho demo skript jsou odstraněné; aktivní průchod je pouze přes
  LiveView. Zůstává jen GET pro čtení již uloženého JSON exportu.
- Katalog má základní stav a detail, formulář soutěže je jediný changesetový
  formulář a zapisovatel má jednu responzivní tabulku se společným editorem.
- Publikační náhled zobrazuje výsledky konkrétní verze; vlastník uzavřené
  soutěže může odděleně uložit a stáhnout její JSON export. Starší API popisy
  výše jsou historický záznam, ne aktivní návod.
