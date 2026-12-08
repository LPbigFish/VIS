# CubeMeet – Backend Implementation Specification

> Historical assignment below was completed. The new implementation assignment is appended under `2026-12-08 — simplification and persistent JSON export`; its explicit decisions supersede conflicting historical requirements, including preservation of the JSON API. No commit or push is authorized for the new assignment.

## 1. Role

Jsi seniorní Elixir/Phoenix vývojář, softwarový architekt a databázový specialista.

Tvým úkolem je implementovat funkční backend informačního systému CubeMeet pro evidenci speedcubingových soutěží, přihlášek, pokusů a výsledků.

Jedná se o univerzitní projekt předmětu VIS – Vývoj informačních systémů.

Hlavním kritériem úspěchu není množství funkcionality, ale:

- Kvalita softwarové architektury.
- Správné rozvrstvení aplikace.
- Konzistentní doménový model.
- Praktické využití návrhových vzorů.
- Integrita dat.
- Implementace pěti netriviálních use cases.
- Použití dvou způsobů uložení dat.
- Jednoduchá obhajitelnost implementace.

Preferuj jednoduchá, srozumitelná a idiomatická řešení před zbytečně komplexními abstrakcemi.

## 2. Pracovní postup

Před zahájením implementace:

1. Prozkoumej existující repository.
2. Prozkoumej dostupnou projektovou dokumentaci a analytické artefakty.
3. Identifikuj již implementovanou funkcionalitu.
4. Vytvoř `docs/IMPLEMENTATION_PLAN.md`.
5. Rozděl implementaci do logických etap.
6. Postupně implementuj jednotlivé etapy a průběžně spouštěj testy.
7. Aktualizuj implementační plán podle skutečného stavu.

Pokud existující kód odporuje této specifikaci, zhodnoť rozpor a zdokumentuj jeho řešení.

Nevytvářej pouze návrh nebo ukázkové snippety. Výsledkem musí být spustitelná a otestovaná aplikace.

## 3. Technologický stack

Použij:

- Elixir a Erlang/OTP.
- Phoenix Framework.
- Ecto a Ecto SQL.
- SQLite prostřednictvím `ecto_sqlite3`.
- Cachex.
- Phoenix PubSub.
- ExUnit.
- Jason pro JSON serializaci.
- Nix Flakes.

Ponech možnost budoucího využití Phoenix LiveView a HEEx.

Použij aktuální stabilní a vzájemně kompatibilní verze závislostí dostupné ve zvoleném nixpkgs.

Nevytvářej vlastní implementaci cache, HTTP serveru, ORM ani autentizační kryptografie.

### Zakázaná rozšíření rozsahu

V této fázi neimplementuj:

- Uživatelské rozhraní.
- HTML stránky ani vlastní HEEx šablony.
- CSS a JavaScript.
- Frontend frameworky.
- Mikroservisy.
- Kubernetes.
- Redis.
- Externí message brokery.
- Přímé používání ETS tabulek.
- Event sourcing.
- Komplexní CQRS infrastrukturu.
- Platební systémy.
- Integraci fyzických timerů.
- Integraci externího WCA API.

UI již bylo navrženo pomocí Google Stitch a bude implementováno samostatným agentem v další fázi.

Připrav veřejná aplikační rozhraní, která budoucí LiveViews budou moci přímo využít.

## 4. Vývojové prostředí – Nix

Vytvoř minimální `flake.nix` podporující:

- `x86_64-linux`
- `aarch64-linux`

Použij jeden vstup nixpkgs. Nepřidávej flake-utils, pokud není nezbytný.

Výchozí návrh:

```nix
{
  description = "CubeMeet development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems = nixpkgs.lib.genAttrs systems;
    in {
      devShells = forAllSystems (system:
        let
          pkgs = import nixpkgs {
            inherit system;
          };

          beam = pkgs.beam.packages.erlang;
        in {
          default = pkgs.mkShell {
            packages = [
              beam.erlang
              beam.elixir
              pkgs.sqlite
              pkgs.git
              pkgs.curl

              pkgs.stdenv.cc
              pkgs.gnumake
              pkgs.pkg-config
            ];
          };
        });
    };
}
```

Tento flake je výchozí návrh. Ověř dostupnost použitých atributů v uzamčené revizi nixpkgs a kompatibilitu Erlang/OTP s Elixirem. V případě potřeby použij konkrétní kompatibilní BEAM package set.

Požadavky:

- Preferuj balíčky dostupné v Nix binary cache.
- Nevytvářej vlastní derivace Erlangu nebo Elixiru bez důvodu.
- Vygeneruj a commitni `flake.lock`.
- Přidej další systémové závislosti pouze v případě prokázané potřeby, například při kompilaci SQLite NIF.
- Nepřidávej PostgreSQL server, Node.js ani Docker do základního devShellu.
- Projekt musí fungovat prostřednictvím `nix develop`.
- Nepoužívej hardcoded cesty do `/nix/store`.
- Ověř evaluaci devShellu pro obě architektury.
- Rozlišuj úspěšnou evaluaci od skutečně ověřeného spuštění na dané architektuře.

Očekávaný workflow:

```bash
nix develop

mix local.hex --force
mix local.rebar --force

mix deps.get
mix ecto.setup
mix test
mix phx.server
```

Vytvoř odpovídající Mix aliasy.

## 5. Architektura systému

Implementuj vrstvený modulární monolit.

Celá aplikace poběží jako jedna OTP aplikace. Není potřeba používat umbrella projekt.

### 5.1 Klientská vrstva

Budoucí klienti:

- Veřejný webový portál.
- Portál soutěžícího.
- Administrace organizátora.
- Mobilní rozhraní zapisovatele.

V této fázi klientskou vrstvu neimplementuj.

### 5.2 Prezentační vrstva

Namespace: `CubeMeetWeb`.

Odpovědnosti:

- HTTP routing.
- JSON API pro demonstraci funkcionality.
- Autentizace uživatelů.
- Získávání identity aktuálního uživatele.
- Parsování a základní validace vstupů.
- Mapování doménových chyb na HTTP odpovědi.
- Serializace výstupů.

Controllers musí být tenké.

Controller nesmí:

- Provádět databázové dotazy přímo.
- Vypočítávat výsledky.
- Rozhodovat o platnosti stavových přechodů.
- Manipulovat s Cachex přímo.
- Koordinovat databázové transakce.

Budoucí LiveViews mají volat stejné aplikační služby jako JSON API. Nemají provádět interní HTTP požadavky na vlastní aplikaci.

### 5.3 Aplikační vrstva

Implementuj čtyři hlavní Phoenix contexts:

- `CubeMeet.Accounts`
- `CubeMeet.Competitions`
- `CubeMeet.Registrations`
- `CubeMeet.Results`

Contexts představují veřejná aplikační rozhraní jednotlivých částí systému.

U složitějších operací využij pojmenované aplikační služby, například `ResultService`.

Odpovědnosti:

- Koordinace use cases.
- Kontrola oprávnění.
- Načtení potřebných entit.
- Volání doménových funkcí.
- Koordinace databázových transakcí.
- Ukládání změn.
- Publikace událostí po úspěšném commitu.

Nevytvářej samostatnou třídu nebo modul pro každou triviální operaci.

### 5.4 Doménová vrstva

Obsahuje:

- Doménové entity.
- Stavové přechody.
- Pravidla registrace.
- Pravidla soutěží.
- Pravidla pokusů.
- Výpočet výsledků.
- Výpočet pořadí.
- Scoring strategies.

Preferuj čisté funkce pracující se structy.

Doménové funkce nesmí záviset na:

- HTTP requestech.
- Phoenix controllerech.
- LiveView socketech.
- Cachex.
- Phoenix PubSub.
- Přímém provádění SQL dotazů.

Ecto schemas lze využít jako reprezentaci doménových entit. Není nutné vytvářet duplicitní persistence a domain structy, pokud nepřinášejí skutečnou výhodu.

Databázové operace však nesmí být součástí čistých doménových funkcí.

### 5.5 Datová a infrastrukturní vrstva

Odpovědnosti:

- Ecto Repo.
- Databázové migrace.
- Databázové dotazy.
- Trvalé uložení dat v SQLite.
- Cachex read models.
- Phoenix PubSub.
- OTP supervision tree.

Databáze je jediný autoritativní zdroj dat.

Cachex obsahuje pouze obnovitelná, odvozená data.

## 6. Doporučená struktura projektu

```text
cubemeet/
├── config/
├── lib/
│   ├── cubemeet/
│   │   ├── application.ex
│   │   ├── repo.ex
│   │   │
│   │   ├── accounts.ex
│   │   ├── accounts/
│   │   │   ├── user.ex
│   │   │   ├── user_token.ex
│   │   │   └── authorization.ex
│   │   │
│   │   ├── competitions.ex
│   │   ├── competitions/
│   │   │   ├── competition.ex
│   │   │   ├── discipline.ex
│   │   │   ├── competition_discipline.ex
│   │   │   ├── round.ex
│   │   │   ├── recorder_assignment.ex
│   │   │   └── competition_service.ex
│   │   │
│   │   ├── registrations.ex
│   │   ├── registrations/
│   │   │   ├── registration.ex
│   │   │   ├── discipline_participation.ex
│   │   │   └── registration_service.ex
│   │   │
│   │   ├── results.ex
│   │   ├── results/
│   │   │   ├── attempt.ex
│   │   │   ├── attempt_change.ex
│   │   │   ├── round_result.ex
│   │   │   ├── result_service.ex
│   │   │   ├── ranking.ex
│   │   │   ├── ranking_strategy.ex
│   │   │   ├── strategies/
│   │   │   │   ├── average_of_five.ex
│   │   │   │   └── best_of_three.ex
│   │   │   └── queries.ex
│   │   │
│   │   └── infrastructure/
│   │       ├── results_cache.ex
│   │       ├── events.ex
│   │       └── results_observer.ex
│   │
│   ├── cubemeet_web/
│   │   ├── endpoint.ex
│   │   ├── router.ex
│   │   ├── controllers/
│   │   ├── plugs/
│   │   └── channels/
│   │
│   └── cubemeet.ex
│
├── priv/
│   └── repo/
│       ├── migrations/
│       └── seeds.exs
│
├── test/
│   ├── cubemeet/
│   ├── cubemeet_web/
│   └── support/
│
├── docs/
│   ├── ARCHITECTURE.md
│   ├── DOMAIN_MODEL.md
│   ├── USE_CASES.md
│   ├── PATTERNS.md
│   ├── API.md
│   ├── DEMO.md
│   └── IMPLEMENTATION_PLAN.md
│
├── scripts/
│   └── demo.sh
├── flake.nix
├── flake.lock
├── mix.exs
├── mix.lock
└── README.md
```

Struktura je doporučená, nikoliv povinnost vytvořit všechny soubory bez ohledu na jejich obsah.

Nevytvářej prázdné abstrakce, generické base services ani univerzální CRUD repository.

## 7. Datový model

Zachovej entity a vztahy z analytického ER diagramu.

Používej anglické názvy modulů, databázových tabulek, funkcí a atributů.

### 7.1 User

Tabulka: `users`

Atributy:

- `id`
- `name`
- `email`
- `hashed_password`
- `can_organize`
- `inserted_at`
- `updated_at`

Pravidla:

- Unikátní normalizovaný email.
- Hesla nikdy neukládat v plaintextu.
- Oprávnění organizátora je podmínkou vytvoření soutěže.
- Organizátor smí spravovat pouze vlastní soutěže.

Uživatel může současně vystupovat jako soutěžící, organizátor i zapisovatel jiné soutěže.

Nepoužívej jediný globální role enum pro vzájemně se nevylučující role.

### 7.2 Competition

Tabulka: `competitions`

Atributy:

- `id`
- `organizer_id`
- `name`
- `location`
- `starts_at`
- `ends_at`
- `capacity`
- `registration_deadline`
- `status`
- `data_version`
- `published_at`
- `results_published_at`
- timestamps

Stavy:

- `draft`
- `published`
- `running`
- `closed`

Pravidla:

- Kapacita musí být kladná.
- Začátek musí předcházet konci.
- Deadline registrací nesmí být po začátku soutěže.
- Před zveřejněním musí existovat alespoň jedna disciplína.
- Uzavřenou soutěž nelze běžným způsobem upravovat.
- `data_version` slouží k optimistické kontrole konzistence při publikaci výsledků.

Stav otevřených registrací odvozuj ze stavu soutěže a registračního termínu.

### 7.3 Discipline

Tabulka: `disciplines`

Atributy:

- `id`
- `name`
- `puzzle_type`
- `scoring_method`

Předdefinované disciplíny:

- 3×3×3 Cube
- 2×2×2 Cube
- 4×4×4 Cube
- Pyraminx
- 3×3×3 One-Handed

Disciplíny vytvoř prostřednictvím seed dat.

Primární demonstrační formát je Average of Five.

### 7.4 CompetitionDiscipline

Tabulka: `competition_disciplines`

Atributy:

- `id`
- `competition_id`
- `discipline_id`

Vazba mezi soutěží a katalogem disciplín.

Unikátní kombinace:

```text
competition_id + discipline_id
```

### 7.5 Round

Tabulka: `rounds`

Atributy:

- `id`
- `competition_discipline_id`
- `number`
- `name`
- `status`
- `format`
- `attempt_count`
- `scheduled_start`
- timestamps

Stavy:

- `scheduled`
- `active`
- `closed`

Formáty:

- `average_of_five`
- `best_of_three`

Pravidla:

- Číslo kola je unikátní v rámci disciplíny soutěže.
- Formát určuje požadovaný počet pokusů.
- Pokusy lze zapisovat pouze do aktivního kola.
- Kolo nelze uzavřít, pokud nejsou výsledky všech očekávaných účastníků kompletní.

Pro hlavní demonstraci vytvoř právě jedno finálové kolo na disciplínu.

Datový model musí umožnit více kol, ale automatický postup soutěžících do dalších kol není součástí povinného MVP.

### 7.6 Registration

Tabulka: `registrations`

Atributy:

- `id`
- `competition_id`
- `user_id`
- `submitted_at`
- `status`
- `rejection_reason`
- `decided_at`
- timestamps

Stavy:

- `pending`
- `approved`
- `rejected`
- `cancelled`

Unikátní kombinace:

```text
competition_id + user_id
```

Pravidla:

- Přihláška musí obsahovat alespoň jednu disciplínu.
- Kapacitu soutěže čerpají schválené přihlášky.
- Přihlášku nelze vytvořit po registračním termínu.
- Zamítnutí musí obsahovat důvod.
- Povolené stavové přechody musí být explicitní.
- Opětovné podání zrušené nebo zamítnuté přihlášky v MVP nepodporuj.

### 7.7 DisciplineParticipation

Tabulka: `discipline_participations`

Atributy:

- `id`
- `registration_id`
- `competition_discipline_id`

Pravidla:

- Disciplína musí patřit do stejné soutěže jako přihláška.
- Kombinace registrace a disciplíny musí být unikátní.
- Stav účasti je odvozen ze stavu přihlášky.
- Neduplicuj `registration_status` jako samostatný měnitelný atribut.

### 7.8 RoundResult

Tabulka: `round_results`

Atributy:

- `id`
- `discipline_participation_id`
- `round_id`
- `best_time_cs`
- `average_time_cs`
- `ranking`
- `result_status`
- `calculation_version`
- timestamps

Stavy výsledku:

- `pending`
- `in_progress`
- `complete`
- `dnf`
- `dns`

Pravidla:

- Jeden výsledek na účastníka a kolo.
- Účast a kolo musí patřit stejné disciplíně soutěže.
- Výsledek kola je odvozen z uložených pokusů.
- `ranking`, `best_time_cs` a `average_time_cs` jsou materializované odvozené hodnoty.

Všechny odvozené hodnoty musí být možné znovu vypočítat z jednotlivých pokusů.

### 7.9 Attempt

Tabulka: `attempts`

Atributy:

- `id`
- `round_result_id`
- `attempt_number`
- `time_cs`
- `penalty_seconds`
- `status`
- timestamps

Stavy:

- `ok`
- `dnf`
- `dns`

Povolené penalizace pro MVP:

- 0 sekund
- 2 sekundy

Čas ukládej jako integer v setinách sekundy.

Příklad:

```text
6.84 s = 684 cs
12.05 s = 1205 cs
```

Nepoužívej floating-point čísla k uložení nebo porovnání soutěžních časů.

Unikátní kombinace:

```text
round_result_id + attempt_number
```

Chybějící pokus reprezentuje absence záznamu. Není ekvivalentem DNF nebo DNS.

### 7.10 AttemptChange

Tabulka: `attempt_changes`

Atributy:

- `id`
- `attempt_id`
- `user_id`
- `changed_at`
- `change_type`
- `reason`
- `previous_values`
- `new_values`

Typy změn:

- `created`
- `corrected`

Auditní historie je append-only.

Každé založení nebo oprava pokusu musí vytvořit auditní záznam.

Původní a nové hodnoty ukládej jako serializované mapy podporované SQLite adaptérem Ecto.

Nevyužívej auditní historii jako event sourcing.

### 7.11 RecorderAssignment

Tabulka: `recorder_assignments`

Atributy:

- `id`
- `round_id`
- `user_id`
- `assigned_at`
- `is_active`

Pravidla:

- Pověření vytváří organizátor dané soutěže.
- Zapisovatel smí zapisovat pouze do kol, ke kterým má aktivní pověření.
- Unikátní kombinace uživatele a kola.
- Pověření lze deaktivovat.

## 8. Databázová integrita

Implementuj odpovídající:

- Foreign keys.
- NOT NULL constraints.
- UNIQUE constraints.
- CHECK constraints.
- Indexy.

Minimálně indexuj:

- Registrace podle soutěže a stavu.
- Soutěže podle organizátora a stavu.
- Kola podle disciplíny soutěže.
- Výsledky podle kola.
- Pokusy podle výsledku.
- Audit podle pokusu a času.
- Pověření podle kola a uživatele.

Ecto changesety používej k validaci dat a mapování databázových chyb.

Databázové constrainty jsou poslední ochranou integrity dat. Samotná aplikační validace není dostatečná.

Nedovol vznik nekonzistentní vazby mezi soutěží, přihláškou, disciplínou, kolem a výsledkem.

## 9. Use cases

### UC01 – Připravit a zveřejnit soutěž

Aktér: Organizátor.

Veřejné operace:

```elixir
Competitions.create_competition(actor, attrs)
Competitions.update_draft(actor, competition_id, attrs)
Competitions.publish_competition(actor, competition_id)
```

Scénář:

1. Organizátor vytvoří koncept soutěže.
2. Vyplní základní údaje.
3. Vybere disciplíny.
4. Nastaví kapacitu a termín registrace.
5. Systém vytvoří odpovídající kola.
6. Organizátor požádá o zveřejnění.
7. Systém ověří oprávnění a úplnost konfigurace.
8. Soutěž přejde do stavu `published`.
9. Soutěž se objeví ve veřejném katalogu.

Alternativní scénáře:

- Uživatel nemá oprávnění zakládat soutěže.
- Chybí disciplíny.
- Neplatná kapacita.
- Neplatné termíny.
- Soutěž již byla zveřejněna.

V případě chyby ponech soutěž v konceptu.

### UC02 – Přihlásit se na soutěž

Aktér: Soutěžící.

Veřejná operace:

```elixir
Registrations.submit_registration(
  actor,
  competition_id,
  discipline_ids
)
```

Scénář:

1. Soutěžící vybere zveřejněnou soutěž.
2. Vybere alespoň jednu nabízenou disciplínu.
3. Odešle přihlášku.
4. Systém ověří registrační termín.
5. Systém ověří duplicitu.
6. Systém ověří disciplíny a dostupnost kapacity.
7. V jedné transakci vytvoří přihlášku a účasti v disciplínách.
8. Přihláška získá stav `pending`.

Alternativní scénáře:

- Registrace uzavřena.
- Duplicitní přihláška.
- Plná kapacita.
- Neplatná disciplína.
- Prázdný výběr disciplín.

Čekající přihláška negarantuje rezervaci místa.

### UC03 – Vyřídit přihlášku

Aktér: Organizátor.

Veřejné operace:

```elixir
Registrations.approve_registration(actor, registration_id)

Registrations.reject_registration(
  actor,
  registration_id,
  reason
)
```

Scénář schválení:

1. Organizátor načte čekající přihlášku.
2. Systém ověří vlastnictví soutěže.
3. Systém znovu ověří kapacitu.
4. Systém změní stav na `approved`.
5. Zapíše čas rozhodnutí.
6. Publikuje událost o vyřízení přihlášky.

Scénář zamítnutí:

1. Organizátor uvede důvod zamítnutí.
2. Systém nastaví stav `rejected`.
3. Uloží důvod a čas rozhodnutí.
4. Informuje soutěžícího prostřednictvím aktualizovaného stavu a aplikační události.

Pokud při schvalování již není dostupná kapacita, nastav `rejected` s odpovídajícím důvodem.

Schvalování musí být odolné vůči souběžným požadavkům. Nesmí dojít k překročení kapacity.

Nevyužívej stav cache k rozhodování o dostupnosti míst.

### UC04 – Zapsat výsledky pokusů

Aktér: Zapisovatel.

Veřejná operace:

```elixir
Results.record_attempt(
  actor,
  round_result_id,
  attrs
)
```

Ukázkový vstup:

```elixir
%{
  attempt_number: 3,
  time_cs: 684,
  penalty_seconds: 2,
  status: :ok
}
```

Scénář:

1. Zapisovatel vybere kolo a soutěžícího.
2. Zadá číslo pokusu, čas a penalizaci nebo DNF/DNS.
3. Systém ověří aktivní pověření zapisovatele.
4. Ověří stav soutěže a kola.
5. Ověří schválenou účast soutěžícího.
6. Ověří platnost času, penalizace a čísla pokusu.
7. Ověří, že pokus ještě neexistuje.
8. Vytvoří pokus.
9. Vytvoří auditní záznam.
10. Přepočítá výsledek soutěžícího.
11. Aktualizuje pořadí kola.
12. Zvýší datovou verzi soutěže.
13. Commitne databázovou transakci.
14. Aktualizuje nebo invaliduje cache.
15. Publikuje událost o změně výsledků.

Uložení pokusu, auditu, výsledku a pořadí musí být atomické.

Při chybě nesmí být žádná část operace uložena.

Existující pokus nesmí být přepsán běžnou operací zápisu.

### UC05 – Uzavřít soutěž a zveřejnit výsledky

Aktér: Organizátor.

Rozděl případ užití do dvou operací:

```elixir
Results.prepare_publication(actor, competition_id)

Results.confirm_publication(
  actor,
  competition_id,
  expected_version
)
```

Příprava publikace:

1. Načti očekávané účastníky a kola.
2. Ověř úplnost výsledků.
3. Identifikuj chybějící pokusy a neuzavřená kola.
4. Vypočítej konzistentní náhled konečných výsledků.
5. Vrať souhrn a aktuální `data_version`.

Příklad odpovědi:

```elixir
{:ok,
 %{
   competition_id: 1,
   data_version: 42,
   ready_to_publish: true,
   missing_attempts: [],
   results: [...]
 }}
```

Potvrzení publikace:

1. Ověř oprávnění organizátora.
2. V databázové transakci znovu načti soutěž.
3. Porovnej `expected_version` s aktuální verzí.
4. Znovu ověř úplnost výsledků.
5. Přepočítej a ulož finální pořadí.
6. Nastav soutěž do stavu `closed`.
7. Ulož čas publikace výsledků.
8. Commitni transakci.
9. Invaliduj cache.
10. Publikuj událost o zveřejnění výsledků.

Pokud došlo ke změně dat po zobrazení náhledu:

```elixir
{:error, :stale_version}
```

Organizátor musí získat nový náhled a znovu potvrdit publikaci.

Pokud chybí výsledky, soutěž zůstává otevřená.

## 10. Podpůrné use cases

Implementuj také nezbytnou podpůrnou funkcionalitu.

### UC06 – Prohlížet soutěže

- Seznam zveřejněných soutěží.
- Detail soutěže.
- Disciplíny.
- Dostupná kapacita.
- Filtrování podle stavu.
- Jednoduché stránkování.

Koncepty nesmí být veřejně dostupné.

### UC07 – Zrušit přihlášku

- Pouze vlastník přihlášky.
- Pouze před zahájením soutěže a v povoleném registračním období.
- Změna stavu na `cancelled`.
- Uvolnění kapacity schválené přihlášky.

### UC08 – Zahájit kolo

Organizátor:

1. Ověří vlastnictví soutěže.
2. Ověří konfiguraci kola.
3. Načte schválené účastníky příslušné disciplíny.
4. Vytvoří pro ně `RoundResult`.
5. Změní stav kola na `active`.
6. Nastaví soutěž na `running`, pokud dosud neprobíhala.

Vytvoření očekávaných výsledků a změna stavu musí být atomické.

Při prvním zahájení kola uzavři registrace. Zbývající čekající přihlášky musí být vyřízeny před zahájením soutěže.

Implementuj také operaci pro uzavření dokončeného kola.

### UC09 – Opravit zapsaný pokus

```elixir
Results.correct_attempt(
  actor,
  attempt_id,
  attrs,
  reason
)
```

Požadavky:

- Aktivní pověření zapisovatele pro dané kolo.
- Neprázdný důvod opravy.
- Kontrola stavu kola a soutěže.
- Aktualizace původního pokusu.
- Audit původních a nových hodnot.
- Přepočet výsledku a pořadí.
- Zvýšení datové verze.
- Aktualizace cache a publikace události po commitu.

Opravu dovol v aktivním kole. Organizátor může před finálním uzavřením soutěže explicitně znovu otevřít dokončené kolo; tato operace musí zvýšit datovou verzi.

Po finálním uzavření soutěže opravu nepovoluj.

### UC10 – Prohlížet výsledky a historii

- Veřejné průběžné žebříčky.
- Konečné výsledky uzavřených soutěží.
- Výsledky podle disciplíny a kola.
- Historie výsledků soutěžícího.

Průběžná data jasně odlišuj od finálních výsledků.

### UC11 – Vypočítat výsledek a pořadí

Interní případ užití využívaný UC04, UC05 a UC09.

Výpočetní logika musí být izolována od databáze a prezentační vrstvy.

## 11. Výpočetní pravidla

Implementuj omezenou podmnožinu WCA scoring pravidel potřebnou pro demonstrační formáty.

Neprezentuj implementaci jako plně certifikovaný WCA soutěžní systém.

### Efektivní čas

Pro platný pokus:

```text
effective_time_cs =
    time_cs + penalty_seconds * 100
```

Příklad:

```text
684 cs + 2 s = 884 cs
```

DNF a DNS nejsou numerické časy.

Pro DNF může být původní naměřený čas evidován, nesmí se však použít při výpočtu jako platný čas.

DNS nesmí obsahovat platný naměřený čas.

### Average of Five

1. Vyžaduj přesně pět zaznamenaných pokusů.
2. Zohledni penalizace.
3. Seřaď výsledky od nejlepšího po nejhorší.
4. Odstraň jeden nejlepší a jeden nejhorší výsledek.
5. Vypočítej průměr zbývajících tří.
6. Zaokrouhli na nejbližší setinu sekundy pomocí integer aritmetiky.

Příklad:

```text
6.00
7.00
8.00
9.00
10.00

Ao5 = 8.00 s
Best = 6.00 s
```

DNF a DNS jsou při výpočtu horší než jakýkoliv platný čas.

- Jeden neplatný pokus lze odstranit jako nejhorší výsledek.
- Dva nebo více neplatných pokusů znamenají neplatný průměr.
- Pět DNS reprezentuje nenastoupení soutěžícího.
- Méně než pět zaznamenaných pokusů znamená nekompletní výsledek, nikoliv DNF.

### Best of Three

1. Vyžaduj tři zaznamenané pokusy.
2. Zohledni penalizace.
3. Vyber nejlepší platný čas.
4. Pokud neexistuje platný čas, výsledek je neplatný.

Tento formát implementuj jako druhou Strategy pro demonstraci rozšiřitelnosti návrhu. Nemusí být součástí výchozí konfigurace disciplín v hlavním demo scénáři.

### Pořadí

Pro Average of Five:

1. Nejlepší platný průměr.
2. Při shodném průměru nejlepší jednotlivý pokus.
3. Při shodě obou hodnot sdílené pořadí.

Příklad sdíleného pořadí:

```text
1, 2, 2, 4
```

Pro Best of Three používej nejlepší jednotlivý pokus.

Nekompletní výsledky nesmí získat definitivní pořadí.

Neplatné výsledky umísti za platné; konkrétní způsob jejich zobrazení a pořadí zdokumentuj jako pravidlo demonstračního systému.

Během probíhajícího kola lze zobrazovat průběžné pořadí již vyhodnotitelných výsledků.

## 12. Návrhové vzory

Implementace musí viditelně demonstrovat následující vzory.

### 12.1 Domain Model

Doménové entity reprezentuj pomocí Elixir structů a modulů obsahujících příslušné chování.

Příklady rozhraní:

```elixir
Competition.publish(competition, now)

Registration.approve(registration, now)

Round.can_record?(round)

Attempt.effective_time(attempt)

RoundResult.recalculate(result, strategy)

Ranking.rank(results, strategy)
```

Funkce mají přijímat potřebná data explicitně.

Nevkládej všechna doménová pravidla do jednoho context modulu.

### 12.2 Service Layer

Aplikační služby koordinují doménové operace.

Například `ResultService`:

- Načte uživatele a pověření.
- Načte kolo a výsledek.
- Zavolá doménové validace.
- Koordinuje transakci.
- Uloží pokus a audit.
- Zavolá scoring strategy.
- Uloží aktualizované výsledky.
- Publikuje událost po commitu.

Veřejné Phoenix contexts tvoří fasádu nad příslušnou funkcionalitou.

### 12.3 Strategy – GoF

Vytvoř behaviour:

```elixir
defmodule CubeMeet.Results.RankingStrategy do
  @callback calculate([struct()]) ::
              {:ok, map()} | {:error, term()}

  @callback ranking_key(map()) :: term()
end
```

Konkrétní typy nahraď přesnějšími typespecs podle skutečné implementace.

Implementace:

```text
RankingStrategy
├── AverageOfFive
└── BestOfThree
```

Strategii vybírej podle formátu kola.

Výpočetní služba nesmí obsahovat duplikovanou scoring logiku pro jednotlivé formáty.

Přidání další strategie má vyžadovat pouze implementaci behaviour a registraci podporovaného formátu, nikoliv přepsání use case.

### 12.4 Observer – GoF

Použij Phoenix PubSub.

Navrhni události:

- `competition_published`
- `registration_submitted`
- `registration_decided`
- `round_started`
- `round_closed`
- `attempt_recorded`
- `attempt_corrected`
- `results_updated`
- `competition_closed`

Příklad topiců:

```text
competition:42
round:15
user:7
```

Příklad události:

```elixir
{:results_updated,
 %{
   competition_id: 42,
   round_id: 15,
   data_version: 18
 }}
```

Subscriber může reagovat na změny a aktualizovat navazující komponenty.

Implementuj alespoň jeden skutečný backendový observer, například supervised `ResultsObserver`, který reaguje na změny a obnovuje leaderboard cache.

Budoucí LiveViews se budou moci přihlásit k odběru stejných událostí.

Nepublikuj události o změně dat uvnitř dosud nepotvrzené databázové transakce.

PubSub není trvalá fronta ani garantovaný systém doručování zpráv.

### 12.5 Repository

Využij `CubeMeet.Repo`.

Složitější a opakovaně používané databázové dotazy izoluj do pojmenovaných query modulů.

Nevytvářej zbytečný generický wrapper nad každou funkcí Ecto Repo.

Prezentační vrstva musí přistupovat k datům prostřednictvím contexts.

### 12.6 Cache-Aside

Implementuj samostatný modul `ResultsCache`, který poskytuje aplikačnímu kódu rozhraní ke Cachex.

Při čtení:

1. Pokus se načíst odpovídající read model z cache.
2. Při cache miss načti konzistentní data ze SQLite.
3. Ulož výsledek do cache.
4. Vrať výsledek volajícímu.

Při změně:

1. Aktualizuj SQLite.
2. Commitni transakci.
3. Invaliduj dotčené cache entries.
4. Publikuj událost.
5. Observer může cache znovu naplnit.

## 13. Dva způsoby uložení dat

### SQLite – persistentní úložiště

Ukládej:

- Uživatele.
- Soutěže.
- Disciplíny.
- Přihlášky.
- Účasti.
- Kola.
- Pověření.
- Pokusy.
- Odvozené výsledky.
- Auditní historii.

SQLite představuje zjednodušenou demonstrační náhradu původně navrženého PostgreSQL serveru.

Neimplementuj SQLite a PostgreSQL současně.

Preferuj přenositelné Ecto dotazy a vyhýbej se zbytečné závislosti na specifickém SQL dialektu.

### Cachex – volatilní in-memory úložiště

Ukládej:

- Materializované žebříčky kol.
- Souhrnné výsledky soutěží.
- Případně veřejné souhrny dokončených soutěží.

Doporučené klíče:

```elixir
{:round_leaderboard, round_id, data_version}

{:competition_results, competition_id, data_version}
```

Používej verzované read models.

Aktuální verzi pro konzistentní čtení ověř v autoritativní databázi. Verzi a odpovídající data načítej v konzistentním snapshotu.

Požadavky:

- Cache miss nesmí být chybovým stavem.
- Restart aplikace nesmí způsobit ztrátu soutěžních dat.
- Cache musí být obnovitelná z databáze.
- Výpadek nebo chyba cache nesmí způsobit rollback již uložených výsledků.
- Použij rozumný TTL, například 60 sekund.
- Nastav limit velikosti cache.
- Zabraň tomu, aby opožděné přepočty obnovily zastaralý read model jako aktuální.
- Nelze využívat cache k rozhodování o oprávněních, kapacitě nebo úplnosti finálních výsledků.

Používej výhradně veřejné Cachex API.

Nevytvářej ani nespravuj vlastní ETS tabulky.

V demonstračním scénáři musí být prokazatelné využití obou úložišť: záznam v databázi, cache miss, cache hit, invalidace a opětovné načtení.

## 14. OTP infrastruktura

V `CubeMeet.Application` nakonfiguruj supervision tree obsahující minimálně:

```text
CubeMeet.Supervisor
├── CubeMeet.Repo
├── CubeMeet.PubSub
├── Cachex
├── ResultsObserver
└── CubeMeetWeb.Endpoint
```

Použij `:one_for_one` strategii, pokud neexistuje konkrétní důvod pro jinou.

Cachex spusť pod supervisorem před komponentami, které na ní závisejí.

Nepoužívej GenServer pouze proto, aby každá doménová entita měla vlastní proces.

Business entity patří do databáze a běžných Elixir struktur. OTP procesy využívej pro komponenty, které skutečně potřebují vlastní životní cyklus.

## 15. Transakce a souběžnost

Používej Ecto.Multi nebo ekvivalentní transakční API podporované uzamčenou verzí Ecto.

Transakční hranice musí odpovídat netriviálním business operacím.

Například zápis pokusu:

```text
Validate authorization
    ↓
Validate competition and round
    ↓
Validate participation and attempt
    ↓
Insert attempt
    ↓
Insert audit record
    ↓
Recalculate round result
    ↓
Recalculate ranking
    ↓
Increment data version
    ↓
COMMIT
    ↓
Invalidate cache
    ↓
Broadcast event
```

SQLite má odlišné vlastnosti souběžných zápisů oproti PostgreSQL.

Proto:

- Ověř podporu WAL režimu.
- Nastav přiměřený busy timeout.
- Ověř možnosti `IMMEDIATE` transakcí v použitém SQLite adaptéru.
- Nepoužívej PostgreSQL `SELECT FOR UPDATE` v SQLite.
- Operace typu check-then-write prováděj způsobem, který zabrání souběžnému porušení invariantu.
- Schvalování přihlášek, zahájení kol, zápisy pokusů a publikaci výsledků vzájemně konzistentně koordinuj.
- Případný SQLite busy konflikt řeš omezeným opakováním celé bezpečně opakovatelné transakce nebo explicitní chybou.
- Nezakrývej databázové konflikty.

Pro finální publikaci použij atomickou kontrolu očekávané datové verze.

Zvyšuj `data_version` při všech změnách ovlivňujících publikační snapshot, zejména:

- Zápis a oprava pokusu.
- Změna účasti soutěžícího.
- Změna stavu kola.
- Změna struktury soutěže.
- Změna stavu soutěže.

Samotné zvýšení verze musí být atomické a nesmí trpět lost-update problémem.

## 16. Autentizace a autorizace

Použij jednoduchou autentizaci pomocí emailu a hesla.

Využij standardní Phoenix autentizační přístup nebo kompatibilní knihovny.

Pokud použiješ Phoenix auth generátor, nevytvářej v této fázi jeho UI. Zachovej pouze potřebnou backendovou funkcionalitu.

Požadavky:

- Bezpečné hashování hesel.
- Náhodně generované neprůhledné autentizační tokeny.
- Uložení pouze hashů tokenů.
- Expirace tokenů.
- Odhlášení a revokace tokenu.
- Identita aktéra získaná ze serverem ověřeného tokenu.

Pro demonstrační JSON API použij Bearer token.

Nikdy nepřebírej identitu nebo oprávnění aktéra přímo z request body.

Oprávnění:

| Operace | Oprávnění |
|---|---|
| Prohlížení soutěží | Veřejné |
| Prohlížení veřejných výsledků | Veřejné |
| Vytvoření soutěže | Uživatel s `can_organize` |
| Úprava soutěže | Její organizátor |
| Přihlášení do soutěže | Autentizovaný uživatel |
| Zrušení přihlášky | Vlastník přihlášky |
| Vyřízení přihlášky | Organizátor soutěže |
| Zahájení kola | Organizátor soutěže |
| Pověření zapisovatele | Organizátor soutěže |
| Zápis pokusu | Pověřený zapisovatel |
| Oprava pokusu | Pověřený zapisovatel |
| Publikace výsledků | Organizátor soutěže |

Kontroly business oprávnění musí existovat v aplikačních službách, nikoliv pouze v HTTP plug.

## 17. JSON API

Vytvoř minimální JSON API umožňující demonstraci všech use cases bez UI.

Použij prefix `/api`.

### Accounts

```text
POST   /api/auth/register
POST   /api/auth/login
DELETE /api/auth/logout
GET    /api/me
```

### Competitions

```text
GET    /api/competitions
POST   /api/competitions
GET    /api/competitions/:id
PATCH  /api/competitions/:id

POST   /api/competitions/:id/publish
GET    /api/competitions/:id/rounds
```

Vytvoření a aktualizace konceptu mohou přijímat konfiguraci disciplín.

Organizátor musí mít také možnost zobrazit vlastní koncepty.

### Registrations

```text
POST /api/competitions/:id/registrations
GET  /api/competitions/:id/registrations
GET  /api/me/registrations

POST /api/registrations/:id/approve
POST /api/registrations/:id/reject
POST /api/registrations/:id/cancel
```

### Rounds

```text
POST /api/rounds/:id/start
POST /api/rounds/:id/close
POST /api/rounds/:id/reopen

POST /api/rounds/:id/recorders
DELETE /api/rounds/:id/recorders/:user_id

GET  /api/rounds/:id/results
GET  /api/rounds/:id/leaderboard
```

### Results

```text
POST  /api/round-results/:id/attempts
PATCH /api/attempts/:id

GET   /api/attempts/:id/history

GET   /api/competitions/:id/results
GET   /api/users/:id/results

GET   /api/competitions/:id/publication-preview
POST  /api/competitions/:id/confirm-publication
```

Endpointy s osobními, administrativními nebo auditními údaji musí mít odpovídající autorizaci.

Není nutné implementovat OpenAPI generátor. Přehledné `docs/API.md` s ukázkovými requesty a odpověďmi je dostačující.

## 18. Chybový model

Veřejné aplikační funkce mají používat konvenční Elixir návratové hodnoty:

```elixir
{:ok, result}

{:error, reason}
```

Předvídatelné doménové chyby:

```elixir
:unauthorized
:not_found
:invalid_state
:registration_closed
:competition_full
:duplicate_registration
:duplicate_attempt
:round_not_active
:missing_attempts
:stale_version
```

Validační chyby mohou využívat Ecto changeset.

Příklad JSON odpovědi:

```json
{
  "error": {
    "code": "duplicate_attempt",
    "message": "Attempt already exists"
  }
}
```

HTTP mapování:

- 400 – syntakticky neplatný vstup.
- 401 – neautentizovaný uživatel.
- 403 – nedostatečná oprávnění.
- 404 – neexistující nebo nepřístupný zdroj.
- 409 – konflikt stavu, duplicita nebo verze.
- 422 – neplatná doménová data.
- 500 – neočekávaná interní chyba.

Nevracej stack traces ani interní databázové chyby klientovi.

## 19. Testování

Použij ExUnit.

Preferuj testování doménových pravidel, skutečných use cases a integračních hranic před testováním implementačních detailů.

### Unit tests

Testuj zejména:

- Stavové přechody soutěže.
- Stavové přechody přihlášky.
- Validaci pokusu.
- Efektivní čas.
- Penalizace.
- Average of Five.
- Best of Three.
- DNF a DNS.
- Nekompletní výsledky.
- Sdílené pořadí.
- Výběr Strategy.

Povinné výpočetní případy:

| Vstup | Výsledek |
|---|---|
| 6, 7, 8, 9, 10 | Ao5 = 8 |
| 6, 7, 8, 9, DNF | Ao5 = 8 |
| 6, 7, 8, DNF, DNF | DNF |
| 6, 7, 8, 9 | Nekompletní |
| 6 s + 2 s | 8 s |
| 6, 7, DNF v Bo3 | Best = 6 |

### Integrační testy

Pro každý hlavní use case implementuj úspěšný a neúspěšný scénář.

Povinné scénáře:

- Zveřejnění validního konceptu.
- Zamítnutí nevalidního konceptu.
- Vytvoření přihlášky s více disciplínami.
- Zamítnutí duplicitní přihlášky.
- Schválení přihlášky.
- Zamítnutí při plné kapacitě.
- Zápis platného pokusu.
- Zamítnutí neoprávněného zapisovatele.
- Zamítnutí duplicitního pokusu.
- Zápis auditu.
- Oprava pokusu.
- Přepočet pořadí po opravě.
- Rollback při chybě během zápisu.
- Zamítnutí publikace neúplných výsledků.
- Zamítnutí zastaralé publikační verze.
- Úspěšná finální publikace.
- Zamítnutí zápisu do uzavřené soutěže.

### Testy souběžnosti

Ověř:

- Dva souběžné požadavky na poslední volné místo.
- Dva souběžné zápisy stejného pokusu.
- Zápis nebo opravu během potvrzování publikace.

Testy musí používat skutečnou izolaci databázových spojení a transakcí. Test uvnitř jediného sdíleného SQL Sandbox spojení nemusí dokazovat bezpečnost souběžnosti.

### Cache tests

Ověř:

- Cache miss.
- Cache hit.
- Invalidaci po změně pokusu.
- Obnovu po vyprázdnění cache.
- Nepoužití zastaralé verze.
- Konzistenci výsledků po restartu cache.

Izoluj cache a PubSub události mezi testy.

### API tests

Ověř:

- Autentizaci.
- Autorizaci.
- Formát requestů a odpovědí.
- Mapování chyb.
- Hlavní end-to-end scénář.

Testy nesmí vyžadovat přístup k externím službám.

## 20. Seed data

Vytvoř reprodukovatelná demonstrační data.

Uživatelé:

- Jeden organizátor.
- Jeden zapisovatel.
- Alespoň čtyři soutěžící.
- Jeden nepověřený uživatel.

Disciplíny:

- 3×3×3 Cube.
- 2×2×2 Cube.
- Pyraminx.

Připrav:

- Koncept nové soutěže.
- Zveřejněnou soutěž s otevřenými registracemi.
- Probíhající soutěž.
- Alespoň jednu již uzavřenou soutěž s výsledky.

Používej relativní datum vůči spuštění seed skriptu, aby registrační termíny fungovaly bez manuálních úprav.

Demonstrační přihlašovací údaje uveď v `docs/DEMO.md`.

Seed data nesmí být automaticky vytvářena v produkčním prostředí.

## 21. Demonstrační scénář

Vytvoř `scripts/demo.sh`.

Skript musí komunikovat se spuštěnou aplikací přes JSON API.

Předveď:

1. Přihlášení organizátora.
2. Vytvoření nové soutěže.
3. Nastavení disciplín a kapacity.
4. Zveřejnění soutěže – UC01.
5. Přihlášení soutěžících – UC02.
6. Schválení a zamítnutí přihlášek – UC03.
7. Pověření zapisovatele.
8. Zahájení kola.
9. Zápis pěti pokusů pro jednotlivé účastníky – UC04.
10. Zobrazení žebříčku.
11. Opravu jednoho pokusu a zobrazení auditní historie.
12. Pokus o předčasnou publikaci s chybějícími výsledky.
13. Dokončení výsledků a uzavření kol.
14. Vytvoření publikačního náhledu.
15. Potvrzení finální publikace – UC05.
16. Zobrazení veřejných konečných výsledků.
17. Ověření, že uzavřenou soutěž již nelze upravovat.

Demonstruj také Cachex:

- První načtení žebříčku.
- Opakované načtení.
- Změnu výsledku.
- Invalidaci původní cache.
- Načtení aktualizovaného žebříčku.

Pro demonstraci cache využij bezpečný lokální diagnostický mechanismus nebo dokumentovaný IEx postup. Nevystavuj veřejný endpoint pro správu cache.

Skript musí skončit nenulovým návratovým kódem při neočekávané chybě.

Použij dostupné nástroje devShellu; pokud skript vyžaduje `jq`, přidej jej do flake.

## 22. Dokumentace

### README.md

Obsah:

- Účel projektu.
- Technologický stack.
- Požadavky.
- Spuštění přes Nix.
- Inicializace databáze.
- Spuštění testů.
- Spuštění demonstrace.

### ARCHITECTURE.md

Obsah:

- Vrstvy systému.
- Odpovědnosti jednotlivých komponent.
- Směr závislostí.
- OTP supervision tree.
- Databázová architektura.
- Cache a distribuce změn.
- Odlišnosti od původního analytického návrhu.
- Budoucí přechod na PostgreSQL.

### DOMAIN_MODEL.md

Obsah:

- Entity.
- Vztahy.
- Stavové přechody.
- Doménové invarianty.
- Výpočetní pravidla.

### PATTERNS.md

Pro každý vzor uveď:

- Jaký problém řeší.
- Proč byl použit.
- Kde je implementován.
- Konkrétní moduly a funkce.
- Jak jeho použití demonstrovat při obhajobě.

Explicitně odliš GoF vzory od architektonických a datových vzorů.

### USE_CASES.md

Pro UC01–UC11 uveď:

- Aktéra.
- Vstupní podmínky.
- Hlavní scénář.
- Alternativní scénáře.
- Výstupní podmínky.
- Implementující moduly.
- Relevantní testy.

### DEMO.md

Připrav stručný návod pro obhajobu:

- Jak aplikaci spustit.
- Jak předvést pět hlavních use cases.
- Jak předvést SQLite a Cachex.
- Které části kódu ukázat vyučujícímu.
- Jak vysvětlit návrhové vzory.
- Jaká omezení má aktuální implementace.

Dokumentaci určenou pro obhajobu piš česky. Kód, názvy modulů a technické identifikátory ponech v angličtině.

## 23. Implementační etapy

### Fáze 1 – Bootstrap

- Inicializace Phoenix projektu bez UI.
- Nix flake.
- SQLite adapter.
- Konfigurace prostředí.
- Supervision tree.
- Testovací infrastruktura.

### Fáze 2 – Datový model

- Ecto schemas.
- Migrace.
- Constrainty.
- Vazby.
- Seed data.

### Fáze 3 – Accounts

- Uživatelé.
- Autentizace.
- Tokeny.
- Oprávnění.

### Fáze 4 – Competitions

- Koncept soutěže.
- Disciplíny.
- Kola.
- Publikace.
- UC01 a UC06.

### Fáze 5 – Registrations

- Přihlášky.
- Účasti v disciplínách.
- Schvalování.
- Kapacitní omezení.
- UC02, UC03 a UC07.

### Fáze 6 – Scoring a Results

- Pověření zapisovatelů.
- Zahájení a uzavření kola.
- Pokusy.
- Auditní historie.
- Strategy.
- Výpočet pořadí.
- UC04, UC08, UC09 a UC11.

### Fáze 7 – Infrastruktura výsledků

- Cachex.
- Cache-Aside.
- Phoenix PubSub.
- Observer.
- UC10.

### Fáze 8 – Publikace výsledků

- Kontrola úplnosti.
- Publikační náhled.
- Optimistická kontrola verze.
- Finální uzavření.
- UC05.

### Fáze 9 – Integrace

- JSON API.
- End-to-end testy.
- Testy souběžnosti.
- Demo skript.
- Dokumentace.

Po každé fázi proveď relevantní testy.

## 24. Kvalitativní požadavky

- Idiomatický Elixir.
- Pattern matching tam, kde zvyšuje čitelnost.
- Explicitní návratové hodnoty.
- Typespecs pro důležitá veřejná rozhraní.
- Přiměřená dokumentace modulů.
- Čisté a samostatně testovatelné doménové funkce.
- Žádné business rules v controllerech.
- Žádné zbytečné abstrakce.
- Žádné skryté globální mutable state mimo spravované infrastrukturní komponenty.
- Žádné hardcoded produkční secrets.
- Žádné neimplementované TODO v povinných use cases.

Před dokončením spusť:

```bash
mix format --check-formatted

mix compile --warnings-as-errors

mix test
```

Dále ověř:

- Inicializaci databáze od nuly.
- Spuštění aplikace.
- Funkčnost seed dat.
- Funkčnost celého demo scénáře.
- Evaluaci Nix devShellu pro x86_64 a aarch64.

Nespokoj se pouze s tím, že se projekt úspěšně zkompiluje.

## 25. Definition of Done

Implementace je dokončena, pokud:

- Všech pět hlavních use cases funguje end-to-end.
- Podpůrné use cases umožňují kompletní průběh soutěže.
- SQLite obsahuje konzistentní persistentní data.
- Cachex prokazatelně uchovává a poskytuje odvozené výsledky.
- Návrhové vzory mají skutečné využití v implementaci.
- Doménová logika je oddělena od HTTP vrstvy.
- Aplikační služby koordinují transakce.
- Neoprávněné změny jsou zamítnuty.
- Duplicity jsou ošetřeny.
- Souběžné zápisy nenarušují doménové invarianty.
- Auditní historie je funkční.
- Finální publikace kontroluje úplnost a datovou verzi.
- Všechny povinné testy procházejí.
- Nix flake a lockfile jsou součástí repository.
- Backend je připraven k napojení budoucího UI.
- Projekt je srozumitelně zdokumentován.

## 26. Finální report

Po dokončení práce uveď:

1. Stručný přehled implementované architektury.
2. Stav jednotlivých UC01–UC11.
3. Implementované návrhové vzory a jejich umístění v kódu.
4. Použití obou datových úložišť.
5. Výsledky testů a validačních příkazů.
6. Přesný postup spuštění aplikace.
7. Omezení a odchylky od specifikace.
8. Architektonická rozhodnutí učiněná během implementace.
9. Doporučené další kroky pro samostatného UI agenta.

Nedeklaruj úspěšné provedení testů nebo podporu konkrétní platformy, pokud nebyla skutečně ověřena.

Prioritou je funkční, konzistentní a snadno obhajitelný informační systém, nikoliv nadměrná komplexita.

---

## Procedural resume instruction (verbatim; original requirements unchanged)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Scoped tooling amendment 20261130-terra (verbatim; CubeMeet remains active, paused)

Scoped tooling amendment only. User asks: opencode.json add 5.6 terra model and make validator use it. Need to save tokens a bit. The follow-up check confirms opencode debug agents loads orchestrator, builder and verifier with correct delegation permissions. Finish ONLY this model config request using native subagent calls to builder and then verifier; do not resume backend work. Validator means existing verifier. Add gpt-5.6-terra under providers.openai.models in native v2 shape and set agents.verifier.model to openai/gpt-5.6-terra, using default reasoning effort. Preserve all other model selections, permissions, commands, plugins, MCPs, app files, staged changes and existing active CubeMeet assignment/progress history. Use a small task/report record for this tooling amendment; do not archive or replace the active assignment. Validate JSON and loaded agents/models with OpenCode diagnostics, no backend tests or unrelated cleanup. Keep worker prompts, reads, reports and outputs bounded to this config request to save tokens. Return exact config diff and honest checks. Only you launch native workers. Do not emulate native subagents with shell or another CLI.

---

## Amendment — simplify workflow, cut auth, UI in scope (verbatim; amends the active CubeMeet assignment)

Edit the agents and implementation plan to simplify the workflow. NO COMPLICATED FEATURES LIKE AUTH. UI is now located in @ui_stitch/ with DESIGN.md.

Attached directory: /home/lpbigfish/Projects/VIS/Project/ui_stitch/

cubemeet_mobiln_z_pis_pokus/
cubemeet_precision_engine/
cubemeet_proch_zen_sout/
cubemeet_vytvo_en_nov_sout_e_a02/
cubemeet_z_pis_v_sledk_pokus_1/
cubemeet_z_pis_v_sledk_pokus_2/
cubemeet_z_pis_v_sledk_pokus_3/

Additional direction: Also use ponytail in every agent

---

## Procedural resume after simplified-workflow amendment (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Procedural resume — T3 correction verification (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Procedural resume — T4 correction (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Procedural resume — interrupted T5 continuation (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Procedural resume — bounded T5 checkpoint (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Workflow amendment — next builder compaction (verbatim; assignment continues)

On next builder invocation, compact the agent

## Clarification — run the skill inside the builder (verbatim; clarifies preceding amendment)

On next builder invocation, run compact skill in the agent

## Clarification/replacement — native compaction authorized (verbatim answer; replaces only the skill-method requirement)

Question shown: The builder has no installed `compact` skill, so it stopped without edits. May I use OpenCode’s native session compaction instead?

User answer (verbatim):

Native compaction (Recommended)

---

## Procedural resume — T6 API dispatch (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Procedural resume — interrupted T7AC2 correction (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Procedural resume — quota-interrupted T8 UI (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## User execution concern (verbatim; no scope replacement)

I feel like the agent is stuck

---

## Procedural resume — interrupted T8D correction (verbatim; no replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## Execution clarification — pause for configured builder quota (verbatim; no scope replacement)

Question shown: Should I pause for the configured builder’s quota reset, or would you like to name another builder model you authorize?

User answer (verbatim):

Pause until reset (Recommended)

---

## Procedural resume — after quota pause (verbatim; ends pause, no assignment replacement)

Resume the current assignment from .opencode/work/assignment.md and .opencode/work/progress.md. Reconcile saved task status with the current files and reports; do not start over. Dispatch the next ready task or independent verification. Additional direction:

---

## AM5 — prioritize a small university demo (verbatim; amends execution/quality scope, not the core system)

make the development faster. Cut corners. It's just a demo for my UNI class

---

## AM6 — one-task builder model authorization (verbatim; no saved configuration change)

Question shown: May I use openai/gpt-5.6-terra for the remaining builder task only, leaving your saved model configuration unchanged?

User answer (verbatim):

Use gpt-5.6-terra (Recommended)

---

## 2026-12-08 — simplification and persistent JSON export (new assignment, verbatim)

The preceding completed assignment is archived in `.opencode/work/archive/20261208-before-simplification/`. This assignment replaces conflicting historical requirements, notably preservation of the full JSON API. Historical one-task model authorization does not carry over.

Pracuješ v existujícím projektu CubeMeet — Phoenix/Elixir informační systém pro speedcubingové soutěže. Proveď zjednodušení implementace a přidej export finálních výsledků do JSON souborů.

Cílem je menší, přehlednější implementace, kterou autor dokáže vysvětlit při školní obhajobě. Zachovej funkční celek, doménová pravidla a návrhové vzory.

## Zadání od vyučujícího

Odevzdává se:
- konzistentní funkční část informačního systému,
- důraz na architekturu, rozvrstvení a návrhové vzory,
- jednoduché uživatelské rozhraní; druhé je výhodou, nikoli povinností,
- alespoň pět netriviálních use casů,
- dva způsoby uložení dat.

Při obhajobě se aplikace spustí, předvedou se use casy a následně se vysvětlí kód, architektura a vzory.

## Závazná rozhodnutí

- Stačí webové UI v Phoenix LiveView.
- Kompletní JSON API není potřeba a má být odstraněno.
- Zachovej jednoduchý HTTP endpoint pro stažení uloženého JSON exportu.
- SQLite zůstává hlavním úložištěm.
- JSON soubory budou představovat druhý způsob trvalého uložení.
- Zachovej Cachex; nepřidávej Redis ani další infrastrukturu.
- Zachovej současný výběr demo uživatele. Nepřidávej hesla ani autentizační systém.
- Nepřidávej druhý frontend, nové frameworky ani zbytečné závislosti.
- Nevytvářej automatické postupy mezi koly ani další nové funkce.

Respektuj AGENTS.md a existující projektový workflow. Starší dokumenty požadující zachování celého JSON API jsou tímto zadáním překonány. Zachovej nesouvisející uživatelské změny.

## 1. Nejprve ověř současný stav

Prohlédni implementaci, její konfiguraci, testy a dokumentaci. Zjisti skutečné závislosti odstraňovaných částí.

Výchozí rozsah je přibližně:
- 9 329 řádků v lib, včetně HEEx šablon,
- 3 043 řádků LiveViews a jejich šablon,
- 1 382 řádků aplikačních služeb,
- 862 řádků API, DTO, parsování parametrů a chybových kontrolerů,
- 850 řádků doménových entit a výpočtů.

Přibližně 2 450 řádků tvoří dokumentační texty, komentáře a prázdné řádky. Testy nejsou v těchto číslech zahrnuté.

Zmenšuj především množství chování a duplicit. Nesnaž se dosáhnout nižšího počtu řádků minifikací nebo plošným mazáním dokumentace.

## 2. Odstraň nepotřebné JSON API

Odstraň REST endpointy a jejich nepotřebné kontrolery, DTO, parsování a pomocné moduly používané pouze API.

Prověř zejména:
- API scope v router.ex,
- controllers/*,
- dto.ex,
- params.ex,
- actor.ex,
- API specifické zachytávání chyb v endpoint.ex,
- scripts/demo.sh a dokumentaci API.

Důležité:
- ActorSession a DemoActor podporují webové UI; jejich potřebné chování zachovej.
- Funkce Results.round_results/1 a Results.attempt_history/2 používá také RecorderLive. Nesmí zmizet jen proto, že původně vznikly pro API.
- Zachovej standardní vykreslení chyb Phoenixu pro web.
- Odstranění API nesmí změnit oprávnění ani pravidla v aplikační vrstvě.
- Aktualizuj odpovídající testy a dokumentaci. Smysluplné kontroly obchodních pravidel zachovej na úrovni kontextů nebo LiveView.

## 3. Zjednoduš webové UI

### Zápis a opravy pokusů

RecorderLive má přibližně 746 řádků a jeho šablona dalších 193. Zjednoduš zejména:

- oddělené vykreslení desktopové tabulky a mobilních karet,
- podobné formuláře pro nový pokus a opravu,
- související duplicitní zpracování stavu.

Preferuj jednu responzivní tabulku a jeden společný formulář s režimem „nový pokus / oprava“.

Zachovej:
- výběr přiděleného kola a účastníka,
- OK, +2, DNF a DNS,
- časy uložené jako celé setiny,
- kontrolu duplicity a oprávnění,
- povinný důvod opravy a auditní historii,
- srozumitelnou validaci a zachování zadaných hodnot při chybě,
- živé aktualizace.

Nevytvářej obecný formulářový framework nebo další komplikovaný stavový automat.

### Katalog

Zachovej přehled soutěží, základní filtr stavu a detail soutěže. Odstraň pokročilé časové a disciplínové filtry, komplikované počty v záložkách a související podpůrný kód, pokud nejsou potřeba pro hlavní průchod.

### Formulář soutěže

Odstraň průvodce kroků a jeho vlastní vyhodnocování připravenosti. Použij jeden běžný formulář s validačními chybami, uložením konceptu a publikací.

Doménové validace znovu využívej z existujících changesetů.

### Publikace výsledků

Do publikačního náhledu doplň skutečnou výsledkovou tabulku. Organizátor musí před potvrzením vidět výsledky a pořadí, nikoli pouze hlášení o připravenosti.

Zachovej potvrzení konkrétní data_version a odmítnutí zastaralého náhledu.

## 4. Zjednoduš opakující se aplikační kód

Prověř a sjednoť:
- opakovaný transakční obal v pěti službách,
- opakované ukládání vypočtených hodnot a pořadí v ResultService a PublicationService,
- nadbytečné větvení a opakovanou dokumentaci stejných pravidel.

Používej existující moduly nebo malý odůvodněný pomocník. Nevytvářej generický repository framework ani další abstraktní vrstvy.

Zachovej:
- rollback při chybě,
- atomické uložení pokusu, auditu, přepočtu a změny verze,
- správný počet zvýšení data_version,
- události odesílané až po commitu,
- opětovné ověření dat při finalizaci.

Read-only snapshoty nyní přebírají globální režim SQLite IMMEDIATE. Uprav je na DEFERRED, aby zbytečně nezískávaly oprávnění zapisovatele. Obchodní zápisy musí dál používat IMMEDIATE.

Cache upravuj pouze tam, kde to přinese skutečné zjednodušení. Zachovej verzování, omezení velikosti, TTL a čtení z databáze při výpadku cache.

## 5. Přidej uložení a stažení JSON výsledků

Přidej jednoduchou funkci dostupnou organizátorovi u uzavřené soutěže:

1. Uživatel zvolí „Exportovat výsledky“.
2. Aplikační vrstva ověří oprávnění a uzavřený stav soutěže.
3. Z existujícího výsledkového snapshotu sestaví JSON.
4. Uloží jej na server jako soubor.
5. Uživatel může tento uložený soubor stáhnout.

Pouhé dynamické vrácení JSON odpovědi nestačí. Musí být prokazatelný zápis a následné čtení souboru.

Použij již dostupný Jason. Nevytvářej nový výpočet výsledků ani paralelní výsledkový model.

Export má obsahovat zejména:
- verzi formátu exportu,
- identifikaci soutěže a verzi dat,
- disciplíny a kola,
- soutěžící, výsledky, pořadí a výsledkové stavy.

Jednotky časů musí být jednoznačné. Neexportuj e-maily, interní oprávnění ani auditní údaje.

Další požadavky:
- adresář exportů nastav jednoduše konfigurací,
- název souboru odvozuj serverově z ID soutěže a verze,
- uživatelský vstup nesmí přímo určovat filesystemovou cestu,
- zabraň zpřístupnění částečně zapsaného souboru,
- opakovaný export stejné finální verze musí být bezpečný,
- chyba zápisu musí být viditelná a umožnit opakování,
- export je samostatná operace po finalizaci; selhání souboru nesmí měnit již uzavřenou soutěž,
- GET endpoint pro stažení nemá vytvářet export.

Nepřidávej samostatnou stránku pro správu archivů, background joby ani synchronizaci databáze se soubory.

## 6. Zachovej požadovaný funkční celek a vzory

Musí fungovat:
1. vytvoření a zveřejnění soutěže,
2. přihlášení soutěžícího,
3. schválení nebo zamítnutí přihlášky,
4. zápis pokusů a výpočet výsledků,
5. uzavření soutěže a publikace výsledků.

Zachovej také podpůrné operace potřebné pro průchod: pověření zapisovatele, start a uzavření kola, opravy s auditem a veřejné výsledky.

Vzory musí zůstat skutečně použité:
- Domain Model — pravidla v entitách,
- Service Layer — koordinace use casů,
- Strategy — Ao5 a Bo3 se společným rozhraním,
- Observer — události přes PubSub a reakce odběratelů.

Strategy a Observer označuj jako GoF vzory. Domain Model a Service Layer jsou architektonické vzory.

## 7. Ověření a výsledek

Z projektového devShellu spusť odpovídající kontroly:
- mix format --check-formatted,
- mix compile --warnings-as-errors,
- relevantní testy a následně celý testovací balík.

Ověř celý průchod pěti UC přes připojené LiveView. Pro export ověř skutečný soubor, jeho obsah, stažení, zamítnutí neoprávněného nebo předčasného exportu a chybu úložiště.

Nevypouštěj kontroly kapacity, souběhu, auditu a publikační verze kvůli zmenšení projektu. Přizpůsob testy záměrně zjednodušenému UI.

Aktualizuj stručný návod ke spuštění a obhajobě. Odstraň neplatné instrukce k již odstraněnému API.

Rozumný orientační cíl je přibližně 7–7,5 tisíce fyzických řádků v lib včetně exportu. Není to tvrdý limit; důležitější je méně duplicit, méně stavů a srozumitelnější struktura.

Na konci uveď:
- co bylo odstraněno a zjednodušeno,
- jak funguje JSON uložení a stažení,
- jak je zachováno pět UC a čtyři vzory,
- počet souborů a řádků před a po úpravách stejnou metodou,
- skutečné výsledky kontrol a případné neověřené části.

Prováděj úpravy v existujícím projektu. Nepřepisuj aplikaci od začátku a neprováděj nesouvisející změny. 

Make it fast.

---

### Execution clarification — alternate builder for completion (verbatim; no requirements replacement)

Question shown:

Mohu pro dokončení úprav použít model gpt-5.6-terra pouze u builderu, bez změny uložené konfigurace?

User answer (verbatim):

Použít gpt-5.6-terra

---

### Scoped amendment — comments (verbatim; clarification pending, no replacement)

Sniž počet komentářů

Clarification question shown:

Myslíte komentáře v kódu, nebo moje průběžné zprávy?

User answer (verbatim):

V kódu

---

### Procedural resume — browser verification tooling (verbatim; no scope replacement)

continue

---

### Scoped amendment — 6×6×6 and Mo3 Strategy (verbatim; extends completed implementation, no replacement)

Přidej do seedu 6x6 disciplinu. Výpočet pomocí Mo3. Demonstrace strategy patternu

### Execution clarification — Terra for completion (verbatim; no scope replacement)

použij terra
