# CubeMeet — soutěžní systém pro speedcubing (demo)

Phoenix LiveView demo pro vytvoření soutěže, přihlášku, rozhodnutí organizátora,
zápis pokusů a finální zveřejnění výsledků. SQLite je zdroj pravdy, Cachex drží
jen obnovitelné verzované výsledky a JSON export je druhé trvalé úložiště.

> Demo nemá přihlašování: herec se vybírá v UI a oprávnění se vždy ověřuje nad
> uloženými daty. Nejde o produkční identitu ani WCA certifikaci.

## Spuštění

```sh
nix develop
DATABASE_PATH=/tmp/opencode/cubemeet/demo.db EXPORT_DIR=/tmp/opencode/cubemeet/exports mix ecto.setup
DATABASE_PATH=/tmp/opencode/cubemeet/demo.db EXPORT_DIR=/tmp/opencode/cubemeet/exports PORT=4001 mix phx.server
```

Otevřete `http://127.0.0.1:4001`. Veřejný katalog je `/`, organizátorská
konzole `/organizace` a zapisovatel `/zapis`. Seed vytvoří demo organizátora,
zapisovatele a soutěžící; výběr herce je v záhlaví.

Kontroly:

```sh
mix format --check-formatted
mix compile --warnings-as-errors
mix test
```

## Obhajoba

1. Organizátor vytvoří koncept, vybere disciplínu a zveřejní jej.
2. Soutěžící podá přihlášku; organizátor ji schválí nebo zamítne.
3. Organizátor pověří zapisovatele a zahájí kolo.
4. Zapisovatel v `/zapis` uloží pokusy (OK/+2/DNF/DNS) nebo je opraví s důvodem.
5. Organizátor uzavře kolo, zkontroluje verzovaný náhled, potvrdí výsledky a u
   uzavřené soutěže uloží/stáhne JSON export.

Export vytváří pouze vlastník uzavřené soutěže. Stažení `/souteze/:id/export`
čte už uložený soubor a nic nevytváří; konečné výsledky jsou veřejné.

Podrobnosti: `docs/DEMO.md`, `docs/ARCHITECTURE.md`, `docs/PATTERNS.md`,
`docs/USE_CASES.md`, `docs/FINAL_REPORT.md`. Historie dřívějšího API zůstává
označená v `docs/IMPLEMENTATION_PLAN.md`; aktivní aplikace REST API nemá.
