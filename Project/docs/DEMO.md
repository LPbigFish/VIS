# Demo — LiveView průchod

```sh
nix develop
DATABASE_PATH=/tmp/opencode/cubemeet/demo.db EXPORT_DIR=/tmp/opencode/cubemeet/exports mix ecto.setup
DATABASE_PATH=/tmp/opencode/cubemeet/demo.db EXPORT_DIR=/tmp/opencode/cubemeet/exports PORT=4001 mix phx.server
```

Na `http://127.0.0.1:4001` přepněte v záhlaví demo herce. Seed obsahuje
organizátora, zapisovatele, čtyři soutěžící a nepověřeného uživatele; hesla se
nepoužívají. Uložená role, vlastnictví a pověření se ověřují v kontextech.
Katalog disciplín má i **6×6×6 Cube (Mo3)** — průměr ze tří pokusů bez ořezu;
výběr 6×6×6 při tvorbě soutěže ukáže Strategy pattern na třetí implementaci.

## Pět use cases

1. **UC01:** jako organizátor otevřete `/organizace/novy`, vyplňte jediný
   formulář, vyberte disciplínu a zvolte „Uložit a zveřejnit“.
2. **UC02–03:** jako soutěžící otevřete detail soutěže, odešlete přihlášku;
   jako vlastník ji v konzoli schvalte nebo zamítněte s důvodem.
3. **UC04:** přidělte zapisovatele, zahajte kolo a v `/zapis` zadejte celé
   setiny času. Oprava vyžaduje důvod a ukáže auditní historii.
4. **UC05:** po kompletním zápisu uzavřete kolo. Náhled ukáže konkrétní
   jména, pořadí a časy stejné `data_version`, kterou potvrzuje; změněná data
   potvrdí až po novém náhledu.
5. U uzavřené soutěže klikněte „Exportovat výsledky“. Po úspěchu se objeví
   odkaz na uložený JSON; chyba úložiště je viditelná a tlačítko lze zopakovat.

SQLite je autoritativní. Cachex je pouze verzovaná cache-aside vrstva; testy
ověřují miss/hit, invalidaci a obnovu. Export je JSON soubor s verzí formátu,
disciplínami, koly, jmény, pořadím, stavy a časy v setinách; neobsahuje e-maily,
oprávnění ani audit.

## Limity

Demo identita není autentizace, SQLite má jednoho zapisovatele a výpočty nejsou
WCA certifikované. Staré HTTP/API a `scripts/demo.sh` instrukce nejsou aktivní.
