# Den 7: Lava Flows

Řešení: [`src/bin/07.rs`](../src/bin/07.rs) · benchmark: [`benches/day07.rs`](../benches/day07.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

## Část 1

**Úloha:** vstup je seznam pojmenovaných bodů v rovině (jména jsou velká písmena). Každý řádek
popisuje jeden bod jedním ze tří způsobů: pevnými souřadnicemi, posunem `(dx, dy)` od jiného
bodu, nebo jako přesný střed mezi dvěma jinými body. Najdi souřadnice bodu `SHOVEL`. Ve vstupu
je hodně řádků, které se hledaného bodu vůbec netýkají. Příklad ze zadání (8 řádků) dává
`10185,13797`.

### Zjištění: jména se opakují

Zadání mluví o tom, že každý bod má jedinečné jméno, ale **náš vstup to nesplňuje**:
790 řádků definuje 590 různých jmen a 192 z nich je definováno víckrát (184 jmen dvakrát,
8 jmen třikrát). Alternativní pravidla pro jedno jméno si (na našem vstupu) neodporují, jen
ho popisují jinou cestou. Dále se odkazuje na 301 jmen, která nemají žádné pravidlo, takže
část bodů nejde vůbec určit (vyřeší se jen 236 z 590 definovaných jmen), a pravidla mohou
tvořit cykly (`B` od `C`, `C` od `B`).

**Proč první verze neodpověděla:** první `parse_rules` ukládal pravidla do mapy
`jméno → pravidlo` a podle zadání („jména jsou jedinečná“) vrátil `None`, jakmile se jméno
objevilo podruhé (`if rules.insert(name, rule).is_some() { return None; }`). Na skutečném
vstupu tedy `part_one` nevypsal žádnou odpověď; rekurze samotná nikdy neselhala, ani se
nespustila. Diagnóza:
1. nezávislý výpočet v Pythonu s přesnými zlomky dal `<answer>`;
2. `uniq -d` na jména ukázal 192 opakovaných jmen;
3. dopředné šíření v Pythonu potvrdilo, že si žádná dvě pravidla neodporují.

Místo povolení duplicit v rekurzi jsme přešli na šíření k pevnému bodu. Důvod: memoizovaný
DFS (rekurze s pamětí) může v cyklu uložit „neznámé“ pro jméno, které se právě počítá, tedy
jen *dočasně*, a to pak platí trvale, i když by ho jiná alternativa určila. Šíření k pevnému
bodu tenhle problém nemá a navíc přirozeně zkontroluje, že si alternativy neodporují.

Doplňující ověření (v Pythonu): rekurze s jedním pravidlem na jméno, kdy „první vyhrává“
nebo „poslední vyhrává“, by na *našem* vstupu náhodou dala stejnou, správnou odpověď.
Obecně na to ale spoléhat nejde.

### Algoritmus (naivní: šíření k pevnému bodu)

`resolve_all`: opakuj průchody přes všechna pravidla. Pravidlo, jehož vstupy jsou už známé, určí
svůj cíl (pokud ještě není známý). Konec, když průchod nic nového nezjistí. Na závěr se
každé pravidlo se známými vstupy vyhodnotí znovu a porovná s uloženou hodnotou: rozpor → `None`.
Střed, jehož souřadnice nejsou celé číslo (lichý součet), se počítá jako „neznámý“, ne jako
rozpor. Pořadí řádků ani cykly nevadí.

Na našem vstupu potřebuje smyčka **13 průchodů** (12, které něco zjistí, a poslední, který jen
potvrdí, že se nic nemění). Složitost O(průchody × pravidla), každé pravidlo = 1–3 hledání v
`HashMap<&str, _>` (hashování řetězce SipHashem).

### Algoritmus (finální: worklist řízený závislostmi)

1. **Parsování + interning** (`Rules::parse`): každé jméno dostane při prvním výskytu číslo
   (ID) 0, 1, 2, … Pravidla pak obsahují jen čísla (`Op::Offset(delta, u32)`,
   `Op::Between(u32, u32)`) a hodnoty bodů leží ve `Vec<Option<Point>>` indexovaném ID.
   Hashuje se jen jednou na výskyt jména při parsování, ne při každém čtení.
2. **Seznam závislostí v CSR** (compressed sparse rows): pro každé jméno seznam pravidel, která
   ho čtou, uložený ve dvou plochých vektorech (`start`, `users`) místo `Vec<Vec<_>>`.
3. **Čítače** (`waiting`): každé pravidlo ví, kolik jeho vstupů je ještě neznámých (0, 1 nebo 2;
   `between X and X` má 2 a v seznamu u `X` je dvakrát).
4. Pravidla s čítačem 0 (`at`) se vyhodnotí hned. Když se jméno poprvé stane známým, jde na
   zásobník. Pro jméno ze zásobníku se sníží čítač všem pravidlům, která ho čtou; pravidlo s
   čítačem 0 se vyhodnotí.
5. **Kontrola rozporů je zadarmo:** každé pravidlo se vyhodnotí *právě jednou*, a to až když
   jsou všechny jeho vstupy známé, tedy s konečnými hodnotami (známé jméno se už nemění).
   Pokud je cíl už známý, výsledek se jen porovná. Proto se vyhodnocuje i pravidlo, jehož
   cíl už je známý, a proto se nesmí skončit u `SHOVEL`: rozpor kdekoli jinde má dát `None`
   stejně jako v naivní verzi.

**Proč dává stejný výsledek jako naivní verze:** pokud žádný rozpor není, obě metody počítají
nejmenší „uzavřenou“ množinu známých bodů a každá hodnota je odvozená z hodnot, které obě
metody přiřadí stejně (indukcí podle pořadí odvození). Pokud rozpor je, najdou ho obě. Tohle
je naše úvaha, kterou kontroluje test na 2 000 náhodných vstupech (viz Testy), ne formální důkaz.

**Složitost:** O(řádky + odkazy) místo O(průchody × řádky); každé pravidlo se vyhodnotí jednou,
každý odkaz se projde jednou. Paměť O(jména + pravidla).

### Optimalizace a proč

Časy z criterionu (µs) na skutečném vstupu. **Měřeno při paralelní zátěži stroje** (load average
~8, běželi další agenti), takže absolutní čísla mezi běhy kolísají až o ~20 % (stejný kód
dal `parse` jednou 52 a jindy 68 µs). Proto u každého běhu uvádíme i `parse_naive`, který se
neměnil, jako kontrolu: poměr `parse / parse_naive` je spolehlivější než absolutní číslo.
Kroky 2–7 jsou samostatné běhy; sloupec resolve se v krocích 4–7 znovu neměřil (parser ho
nemění).

| Krok | parse | parse / parse_naive | resolve | celé `part_one` | Co se změnilo |
|---|---|---|---|---|---|
| 1. naivní (`part_one_naive`) | 72–75 | 1,00 | 368–381 | 444–483 | `&str` klíče, 13 průchodů |
| 2. interning (SipHash) + stejná smyčka (`resolve_passes`) | 150 | 1,70 | 16,8 | – | `Vec` místo `HashMap` v resolve |
| 3. worklist (`resolve`) | 150 | 1,70 | **6,0** | 160 | práce úměrná odkazům, ne průchodům |
| 4. vlastní rychlý hasher (Fx) | 115 | 1,60 | – | 129 | levnější hash krátkých řetězců |
| 5. parser po slovech (`parse_line_fast`) | 86 | 1,16 | – | 90 | žádné hledání podřetězců |
| 6. předalokace (`with_capacity`) | 61 | 0,77 | – | 67 | žádné přealokování a rehash |
| 7. **finální:** jméno ≤ 8 bajtů jako klíč `u64` | 52 | 0,72 | – | 58 | hash a porovnání = 1 operace |
| finální, jeden celý běh (`cargo bench --bench day07`) | 68 | 0,90 | 6,5 | 61 | stejný kód jako krok 7 |

Kroky 4 a 7 jsou v tabulce v rámci šumu (rozptyl poměru stejného kódu je ±0,1), proto jsme
je ověřili **ablací v jednom běhu**: tři varianty parseru se stejným parserem po slovech a
předalokací, lišící se jen mapou jmen, třikrát po sobě (6 s měření):

| Mapa jmen | běh 1 | běh 2 | běh 3 |
|---|---|---|---|
| `parse_naive` (kontrola) | 80,8 | 77,6 | 77,7 |
| `HashMap<&str, u32>` (SipHash) | 75,9 | 73,0 | 74,4 |
| `FxHashMap<&str, u32>` | 64,3 | 65,0 | 62,8 |
| **`u64` klíč + Fx (finální)** | **60,4** | **59,1** | **59,6** |

Fx tedy ušetří ~11 µs (~15 %), klíč `u64` dalších ~4 µs (~6 %). Pořadí bylo ve všech třech
bězích stejné, ale zisk `u64` klíče je malý (intervaly criterionu se v jednotlivých bězích
překrývají) a stojí druhou mapu pro dlouhá jména. Ponechali jsme ho; kdyby šlo o čitelnost,
je to první kandidát na odstranění. Dočasné varianty jsme po měření z kódu smazali.

`cargo time 7` (finální): **56,8 µs**. Jedno studené spuštění `cargo solve 7 --release`:
naivní 570 µs, finální 154–249 µs (studený start, cache, zátěž; jedno spuštění je velmi
nepřesné).

Proč a co jsme se naučili:
- **Interning (krok 2) byl největší skok v resolve: 370 → 17 µs (~22×).** Naivní smyčka při
  každém čtení hashuje řetězec SipHashem a hledá v tabulce; po interningu je čtení jeden
  index do `Vec`. Práce se tím ale přesunula do parsování (72 → 150 µs), kde se hashuje
  každý výskyt jména (~1 800×: 790 cílů + 1 015 odkazů).
- **Worklist (krok 3): dalších ~2,8×.** Naivní smyčka projde 13 × 790 pravidel, i když se v
  pozdějších průchodech skoro nic nemění. Worklist sáhne na každé pravidlo jen tolikrát, kolik
  má vstupů. Proti kroku 2 je zisk menší, než by napovídalo „13 průchodů“: jeden průchod
  přes `Vec` je levný a worklist má vlastní režii (stavba CSR, čítače).
- **Po kroku 3 tvoří parsování ~90 % času**, takže další kroky míří tam:
  - **Fx hasher (krok 4):** výchozí `HashMap` používá SipHash, odolný proti útokům
    („hash flooding“), ale pomalý na krátké klíče. Fx (podle `FxHasher` z rustc) je na každých
    8 bajtů jedna rotace, xor a násobení. Napsali jsme ho sami (~20 řádků), protože do
    `Cargo.toml` jsme nechtěli přidávat závislost. Zisk ~15 % (viz ablace; v tabulce kroků
    je většina rozdílu 150 → 115 µs způsobena tím, že se stroj mezi běhy uvolnil).
  - **Parser po slovech (krok 5):** `split_once(" is ")` hledá 4bajtový vzor (obecný algoritmus
    hledání podřetězce s režií na rozjezd). Nová verze dělí řádek na slova podle mezery
    a čísla čte po bajtech. Poměr 1,60 → 1,16. Je o něco přísnější: jména nesmí obsahovat
    mezeru, kolem čísel nesmí být mezery (naivní parser je ořezává) a čísla mají nejvýš
    18 číslic. Na našem vstupu i v testech je to jedno.
  - **Předalokace (krok 6):** počet řádků (spočítání `\n`, jeden rychlý průchod) určí
    kapacitu `Vec` pravidel; kapacita mapy jmen je odhad 1,5 × řádky (máme 891 různých jmen
    na 790 řádcích). Poměr 1,16 → 0,77, víc, než jsme čekali. **Hypotéza:** každé zvětšení
    hashovací tabulky znovu zahashuje a přestěhuje všechny dosavadní položky a vstup je dost
    malý, aby to tvořilo velkou část práce. Neověřovali jsme zvlášť.
  - **Klíč `u64` (krok 7):** jména ≤ 8 bajtů se zabalí do jednoho `u64` (doplněno nulami;
    předpokládáme, že jména neobsahují nulový bajt, takže dvě různá jména nedají stejný klíč).
    Hash je pak jedno násobení a porovnání jedna instrukce místo porovnání řetězců. Delší
    jména jdou do druhé mapy s klíčem `&str`, takže řešení funguje pro libovolně dlouhá jména
    (test s dlouhým jménem). Zisk ~6 % (viz ablace).

Zamítnuté / nezkoušené pokusy:
- **`trim_ascii` místo `trim`** při dělení na řádky: 59 µs, poměr k `parse_naive` 0,78 proti 0,72–0,77 bez změny, tedy v rámci šumu →
  nepřijato.
- **Řešení „na požádání“ jen od `SHOVEL`** (rekurze s memoizací): **nezkoušeno**, protože
  mění význam: rozpor v pravidlech, na kterých `SHOVEL` nezávisí, by nenašlo, zatímco naivní
  verze vrací `None` při rozporu kdekoli. Navíc je s alternativními pravidly a cykly
  záludné: když DFS narazí na jméno, které se právě počítá (cyklus), musí ho brát jako
  „zatím neznámé“; kdyby si to zapamatoval jako trvalé „nejde určit“, mohl by odmítnout jméno,
  které jde určit jinou alternativou. Při ~6 µs za resolve by zisk byl stejně malý.
- **Menší typy** (`i32` souřadnice, `Op` bez `Point` uvnitř) by ušetřily paměť, ale na čase
  (resolve 6 µs) by se to neprojevilo. Nezkoušeno.

### Testy

`cargo test --bin 07` (8 testů):
- `test_part_one`: příklad ze zadání, obě verze;
- `test_intermediate_locations`: mezivýsledky příkladu (`B`, `D`, `C`) a že `G` zůstane
  neznámé (odkazuje na nedefinované `H`);
- `test_repeated_names_and_cycles`: druhé (shodné) pravidlo pro jméno a neřešitelný cyklus;
- `test_conflicting_rules_are_none`: rozpor přímo u `SHOVEL` i rozpor u nesouvisejícího jména;
- `test_odd_midpoint_is_unknown_not_conflict`: střed s polovičními souřadnicemi je
  „neznámý“, `SHOVEL` se určí jiným pravidlem;
- `test_parser_edge_cases`: `\r\n`, prázdné řádky, mezery okolo, znaménko `+`,
  `between X and X`, odkaz sám na sebe, jméno delší než 8 bajtů; chybné řádky → `None`;
- `test_optimised_matches_naive_on_random_inputs`: 2 000 náhodných vstupů (vlastní generátor
  xorshift, bez závislosti `rand`). Vstupy vznikají ze „skutečné“ polohy každého bodu, takže
  alternativní pravidla souhlasí; přidává se nedefinované jméno, cyklus, občas úmyslný
  rozpor nebo lichý střed a řádky se zamíchají. Porovnává se poloha **každého** jména (ne jen
  `SHOVEL`) mezi `resolve_all`, `resolve_passes` a `resolve` a test hlídá, že nastaly oba
  výsledky (`Some` i `None`) aspoň 100×, aby neprošel naprázdno.

### Benchmark a profilování

- `cargo bench --bench day07`: měří zvlášť `parse_naive`, `resolve_naive`, `part_one_naive`,
  `parse`, `resolve_passes`, `resolve` a `part_one`. Před měřením ověří, že všechny verze
  dávají na skutečném vstupu stejný výsledek. Čísla viz tabulka.
- `cargo solve 7 --dhat` (report `dhat-heap-07-part1.json`):

  | Verze | celkem | alokací | špička | na konci |
  |---|---|---|---|---|
  | naivní | 148 212 B | 19 | 82 704 B | 16 B |
  | finální | 113 514 B | 16 | 79 112 B | 16 B |

  Odkud bajty jsou: **naivní** – `Vec<(&str, Rule)>` roste zdvojováním (9 alokací,
  114 kB celkem; položka má 56 B) a `HashMap<&str, Point>` známých bodů se 8× zvětšuje
  (34 kB). **Finální** – mapa jmen s předalokovanou kapacitou 1 186 → 2 048 slotů × 17 B
  = 34,8 kB; pravidla 791 × 32 B = 25,3 kB; `Vec<Option<Point>>` známých bodů 891 × 24 B
  = 21,4 kB; seznam jmen `Vec<&str>` 1 186 × 16 B = 19,0 kB; CSR (`start`, jeho kopie
  `fill`, `users`) 3,6 + 3,6 + 4,1 kB; čítače 790 B; zásobník jmen roste po kouscích (6 malých
  alokací, 1 kB). 16 B na konci je nejspíš výsledný `String`, který `part_one` vrací
  (neověřeno). Bajtů ubylo jen o čtvrtinu: předalokace nahradila opakované zvětšování, ale
  mapa jmen je kvůli odhadu kapacity zhruba dvakrát větší, než je potřeba.

### Otevřené otázky

- Proč předalokace (krok 6) pomohla tolik (−25 µs)? Hypotéza s rehashováním výše není změřená
  zvlášť (např. počítadlem rehashů nebo profilerem CPU).
- Parsování je ~90 % času. Další možnosti (nezkoušeno): jeden průchod po bajtech bez
  `lines()`, nebo přesnější odhad počtu jmen (menší mapa).
- Zadání tvrdí, že jména jsou jedinečná, vstup ne. Řešení proto bere všechna pravidla a
  kontroluje, že si neodporují; pokud by se část 2 opírala o jiný výklad, bude potřeba to
  přehodnotit.

### Výsledek

Na našem vstupu `<answer>` (ověřeno i nezávisle v Pythonu přesnými zlomky; zatím
neodesláno).

## Sekvenční přeměření

Tabulky výše vznikly pod zátěží (pět agentů měřilo souběžně). 8. 12. 2026 jsme všechny
benchmarky (`cargo bench --bench dayNN`, dny 1–8) spustili znovu postupně, jeden po druhém
(load average ≈ 2,5–4,5). Medián criterionu:

| Měření | Čas |
|---|---|
| `part_one_naive` | 426,8 µs |
| `part_one` | **57,6 µs** |
| parse: naivní / finální | 70,8 / 51,1 µs |
| resolve: naivní / průchody na číslech / podle závislostí | 352,1 / 16,3 / 5,78 µs |

Závěry z tabulek výše platí; absolutní čísla se liší jen v jednotkách procent.

## Část 2

Odemkne se až po odeslání správné odpovědi na část 1.
