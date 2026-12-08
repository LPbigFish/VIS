# Use cases

| UC | Aktér / předpoklad | Hlavní tok; alternativa; výsledek | Modul / test |
| --- | --- | --- | --- |
| 01 | organizátor | koncept → publikace; neplatné nechá koncept; kola vytvořena | `Competitions.publish_competition/2`; `competitions_test.exs` |
| 02 | soutěžící, published/okno | přihláška+účasti atomicky; duplicita/termín odmítnut; pending | `Registrations.submit_registration/3`; `registrations_test.exs` |
| 03 | vlastník, pending | schválí/zamítne; plno uloží rejected; rozhodnuto | `approve_registration/2`; `registration_concurrency_test.exs` |
| 04 | pověřený zapisovatel, active | pokus+audit+přepočet; duplicitní pokus odmítnut | `Results.record_attempt/3`; `results_test.exs` |
| 05 | vlastník | preview → potvrzení verze; neúplné/stará verze odmítnuty; closed | `Results.confirm_publication/3`; `publication_test.exs` |
| 06 | veřejnost | katalog/detail; koncept není veřejný; kapacita viditelná | `list_public_competitions/1`; `competitions_test.exs` |
| 07 | vlastník přihlášky | zruší před startem; po okně odmítnuto; kapacita se uvolní | `cancel_registration/2`; `registrations_test.exs` |
| 08 | vlastník | pověří, start/close/reopen; pending/neúplné odmítnuty | `Competitions.start_round/2`; `results_test.exs` |
| 09 | zapisovatel | oprava s důvodem+audit; bez pověření/po close odmítnuta | `Results.correct_attempt/4`; `results_test.exs` |
| 10 | veřejnost | průběžný/final leaderboard; koncept/soukromá data skryta | `round_leaderboard/1`; `public_results_test.exs` |
| 11 | systém | Ao5/Bo3/Mo3, DNF/DNS/remízy; neúplné bez ranku | `RankingStrategy`; `scoring_test.exs` |
