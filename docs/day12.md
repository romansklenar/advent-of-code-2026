# Den 12: Unfathomable Workshop

Řešení: [`src/bin/12.rs`](../src/bin/12.rs) · benchmark: [`benches/day12.rs`](../benches/day12.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

Poslední den akce má jen jednu úlohu. Druhou hvězdu dostane, kdo má všechny ostatní, a získává
se tlačítkem na stránce, ne odpovědí (viz „Druhá hvězda“ níže; získaná 12. 12., 24/24). Odpověď byla přijatá
12. 12. 2026 ve 12:52. Plánovaný běh začal v 6:14 a přerušil ho výpadek sezení
(scratchpad se smazal), takže dokončení čekalo na ruční „retry“.

## Úloha

Schéma popisuje typy místností. Každá má jednoznakové jméno a dva tvary:

- **rekurzivní šablonu:** čtvercová mřížka jmen jiných místností;
- **obyčejný (mundánní) tvar:** čtvercová mřížka zdí a volných políček s jedněmi dveřmi
  uprostřed každé strany.

Mapa vznikne tak, že se šablona místnosti `T` osmkrát rekurzivně rozvine (každé jméno se
nahradí celou šablonou té místnosti) a nakonec se každé jméno nahradí obyčejným tvarem.
Hledá se nejkratší cesta (kroky nahoru, dolů, vlevo, vpravo) z libovolného volného políčka
levého sloupce do libovolného volného políčka pravého sloupce.

Příklad: šablony 5 × 5 a tvary 5 × 5. Bez rozvinutí vznikne mapa 25 × 25 s cestou 40 kroků,
po osmi rozvinutích mapa 9 765 625 × 9 765 625 s cestou 19 472 200 kroků.

Náš vstup má 36 místností, šablony 19 × 19 a tvary 19 × 19, všechny dveře uprostřed stran.
Výsledná mapa má stranu 19¹⁰ ≈ 6,1 · 10¹² políček, takže ji sestavit nejde.

## Algoritmus 1: sestavit mapu a BFS (`solve_naive`, `build`, `crossing_bfs`)

Mapu sestavíme rekurzivně a spustíme BFS ze všech volných políček levého sloupce. Funguje jen
pro malý počet rozvinutí: na našem vstupu má mapa po jednom rozvinutí 6 859 × 6 859 políček
(47 milionů) a sestavení s BFS trvá 142 ms. Po osmi rozvinutích je nepoužitelná, proto tento
den nemá `part_one_naive`. Referencí je `solve_naive(input, rozvinutí)` pro malé případy.
BFS jde po vrstvách a pamatuje si jen „navštíveno“ (`bool`), ne vzdálenost: na mapě po jednom
rozvinutí to je 47 MB místo 376 MB.

## Algoritmus 2 (finální): shrnutí bloků po úrovních (`part_one`, `solve`, `compose`)

**Blok** úrovně L je místnost rozvinutá do hloubky L: úroveň 0 je obyčejný tvar, úroveň L je
mřížka bloků úrovně L − 1 podle šablony. Zvenku nás u bloku zajímá jen:

- **porty:** políčka na okraji, kterými lze blokem projít. Port, ze kterého se nedá dojít
  k žádnému jinému portu, se zahodí (`prune`);
- **vzdálenosti mezi porty** uvnitř bloku.

To je `Summary`. Shrnutí úrovně L se spočítá ze shrnutí úrovně L − 1 (`compose`):

1. uzly grafu jsou porty všech 19 × 19 podbloků;
2. hrany jsou vzdálenosti uvnitř podbloků a krok délky 1 mezi protilehlými porty sousedních
   podbloků (stejná pozice na společné hraně);
3. Dijkstra z každého portu na vnějším okraji dá vzdálenosti mezi okrajovými porty, a to je
   shrnutí bloku.

Shrnutí se počítá pro všech 36 místností na úrovni 0 až 9 (šablona `T` je úroveň 1 a osm
rozvinutí přidá osm úrovní). Odpovědí je nejmenší vzdálenost z portu na levé straně do
portu na pravé straně bloku `T` úrovně 9.

Výpočet je přesný i v případě, že nejkratší cesta vyjde z podbloku a vrátí se do něj:
v grafu úrovně L jsou všechny podbloky i spoje mezi nimi.

### Proč je to rychlé

Na našem vstupu má **každý blok na každé straně nanejvýš jeden živý port**, a to na všech
úrovních. Rozložení portů je dokonce na všech úrovních stejné jako u obyčejného tvaru
(0–4 porty na místnost). Graf v `compose` má proto jen asi 1 000 uzlů. Celkem se spustí
zhruba 1 400 Dijkstrových algoritmů.

Obecně to tak být nemusí. Testy s otvory kdekoli na okraji místnosti ukázaly až 494 portů
na blok už po dvou úrovních, a pak je výpočet všech dvojic drahý. Zadání ale dává každé
místnosti jen jedny dveře uprostřed strany, a prořezávání mrtvých portů pak drží jejich počet
malý.

Složitost: O(úrovně · místnosti · P · (n² · P) log) pro P portů na blok a šablonu n × n.

### Optimalizace a proč

| Krok | `part_one` (benchmark) | Proč |
|---|---|---|
| sousedé jako `Vec<Vec<(uzel, váha)>>` | 12,5 ms | výchozí stav |
| sousedé v jednom poli (CSR: `start[u]..start[u + 1]`) | 9,7 ms (−22 %) | místo ~1 000 malých alokací v každém `compose` dvě velké |
| symetrie: poslední okrajový port bez vlastní Dijkstry, plochý `first` (po `/simplify`) | 7,7 ms (−39 %) | graf je neorientovaný, takže `dist[a][b] = dist[b][a]`; při čtyřech okrajových portech odpadne čtvrtina běhů |

Měření ukázalo, že polovinu času tvořila stavba grafu a polovinu Dijkstra. Uzly vznikají
v pořadí, ve kterém se zpracovávají, takže pole začátků lze plnit přímo při vkládání hran.

### Zamítnuté pokusy

- **Nepřevzato z `/simplify`:**
  - **stavba topologie grafu jednou na místnost a na každé úrovni jen dosazení vah:**
    odhad 35–45 % času, ale potřebuje kontrolu, že se rozložení portů nezměnilo;
  - **výpočet jen místností potřebných pro `T`** (asi 10 %);
  - **zabalení vzdálenosti a uzlu do jednoho `u64` v haldě** (5–10 %).

  Při 7,7 ms to nestálo za složitější kód.
- **Předčasné ukončení Dijkstry,** jakmile jsou vyřešené všechny okrajové porty: bez měřitelného
  efektu (−0,6 %). Okrajové porty jsou na opačných stranách bloku, takže Dijkstra stejně
  projde skoro celý graf.

## Nezávislé ověření

1. **Hrubá síla na skutečném vstupu:** BFS na sestavené mapě dal pro 0 rozvinutí 1 216 kroků
   a pro 1 rozvinutí 36 418 kroků, stejně jako hierarchický výpočet.
2. **Prototyp v Pythonu** (stejná myšlenka, nezávislý kód, porty jako slovníky) dal na příkladu
   40 a 19 472 200 a na vstupu stejné `<answer>`.
3. **Příklad:** hrubá síla i hierarchie pro 0, 1 a 2 rozvinutí, hierarchie i pro osm.

## Testy

- `test_part_one`: příklad ze zadání (19 472 200);
- `test_small_expansions_match_brute_force`: příklad pro 0–2 rozvinutí, hrubá síla proti
  hierarchii (0 rozvinutí = 40 ze zadání);
- `test_random_schematics_match_brute_force`: 300 náhodných schémat (2–5 místností, šablony
  3 × 3, tvary 5 × 5). Dvě třetiny mají dveře jen uprostřed stran jako v zadání a testují se
  pro 0–2 rozvinutí. Třetina má otvory kdekoli na okraji (rohová políčka jsou porty obou
  stran) a testuje se pro 0–1 rozvinutí, protože tam počet portů roste;
- `test_example_keeps_one_port_per_side`: na příkladu má každý blok na každé úrovni nanejvýš
  jeden živý port na stranu. Hlídá předpoklad, na kterém stojí rychlost metody;
- `test_no_crossing_is_none`: mapa bez volného políčka vrací `None`.

## Benchmark a profilování

`cargo bench --bench day12` (Apple Silicon, release, skutečný vstup, stroj byl vytížený):

| Funkce | Čas |
|---|---|
| `day12_full/parse` | 0,16 ms |
| `day12_full/part_one` (8 rozvinutí) | 7,7 ms |
| `day12/naive_one_expansion`, tj. `solve_naive(_, 1)` (mapa 6 859²) | 142 ms |
| `day12/solve_one_expansion`, tj. `solve(_, 1)` | 2,2 ms |

DHAT (`cargo solve 12 --dhat`, jen soubor `dhat-heap-12-part1.json`, protože poslední den
nemá druhou část): celkem 18,2 MB v 11 985 blocích (před `/simplify` 18 149), špička jen
220 kB. Shrnutí jsou malá; celkový objem dělají opakované grafy v `compose`
(10 úrovní × 36 místností).

## Úprava `tests/answers.rs`

Poslední den nemá funkci `part_two`. Makro `days!` má proto druhý seznam
`part one only: day12 = "../src/bin/12.rs"`. Vedle `solve` generuje i `parts(den)`, takže
test rozliší neznámý den („not listed“) od neexistující části („has no part 2“). Ověřuje se
to dřív, než se hledá vstup, aby se překlep nepočítal jako „skipped“.

## Code review a zjednodušení (12. 12. 2026)

- **Code review:**
  - konce řádků `\r\n` a kontrola jednoznakových jmen místností;
  - odstraněný `part_one_naive`, který by na skutečném vstupu spotřeboval veškerou paměť;
  - méně paměti v BFS hrubé síly;
  - přesnější hlášení v `tests/answers.rs`.
- **`/simplify`:**
  - společná funkce `neighbours`;
  - velikost bloku se odvozuje místo ukládání v `Summary`;
  - protější strana jako `side ^ 2`;
  - `Schematic::start` jako pole;
  - kontrola, že všechny šablony a mřížky jsou čtvercové a stejně velké;
  - komentář, proč má otevřené rohové políčko dva porty;
  - symetrie vzdáleností v Dijkstře.

## Druhá hvězda

Když jsou všechny ostatní hvězdy hotové, objeví se pod „Part Two“ tlačítko
**[Deliver The Supplies]**. Je to formulář s pevnou odpovědí, ne úloha. Při kopírování textu
stránky (a v Markdownu z aoc-cli) tlačítko zmizí a zbude jen „You have enough stars to .“.
Plánovaný běh ho proto nestiskl a nechal ho na uživateli. Uživatel ho stiskl 12. 12. 2026:
**24 z 24 hvězd, celý Advent of Code 2026 hotový.**

## Výsledek

Na našem vstupu `<answer>` (přijato na adventofcode.com 12. 12. 2026).
