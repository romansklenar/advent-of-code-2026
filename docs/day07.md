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
    `Cargo.toml` jsme nechtěli přidávat závislost. Teď je v knihovně (`src/fx.rs`,
    `advent_of_code::fx::FxHashMap`) a sdílí ho i den 5. Zisk ~15 % (viz ablace; v tabulce kroků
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

`cargo test --bin 07` (8 testů části 1; s částí 2 celkem 16, viz níže):
- `test_part_one`: příklad ze zadání, obě verze;
- `test_intermediate_locations`: mezivýsledky příkladu (`B`, `D`, `C`) a že `G` zůstane
  neznámé (odkazuje na nedefinované `H`);
- `test_repeated_names_and_cycles`: druhé (shodné) pravidlo pro jméno a neřešitelný cyklus;
- `test_conflicting_rules_are_none`: rozpor přímo u `SHOVEL` i rozpor u nesouvisejícího jména;
- `test_odd_midpoint_is_unknown_not_conflict`: střed s polovičními souřadnicemi je
  „neznámý“, `SHOVEL` se určí jiným pravidlem;
- `test_parser_edge_cases`: `\r\n`, prázdné řádky, mezery okolo, znaménko `+`,
  `between X and X`, odkaz sám na sebe, jméno delší než 8 bajtů; chybné řádky → `None`;
- `test_part_one_overflow_is_none`: řetěz 11 posunů po 9·10¹⁷ přeteče `i64` → `None` v obou
  verzích (i když na něm `SHOVEL` nezávisí, stejně jako v části 2; dřív pád v debug buildu
  a tiché přetečení v release). Střed dvou bodů blízko `i64::MAX`, jejichž součet přeteče,
  dá `None` v obou částech a všech verzích; menší střed stejného tvaru projde;
- `test_optimised_matches_naive_on_random_inputs`: 2 000 náhodných vstupů (generátor
  xorshift sdílený v knihovně, `advent_of_code::rng::XorShift`, bez závislosti `rand`). Vstupy vznikají ze „skutečné“ polohy každého bodu, takže
  alternativní pravidla souhlasí; přidává se nedefinované jméno, cyklus, občas úmyslný
  rozpor nebo lichý střed a řádky se zamíchají. Porovnává se poloha **každého** jména (ne jen
  `SHOVEL`) mezi `resolve_all`, `resolve_passes` a `resolve` a test hlídá, že nastaly oba
  výsledky (`Some` i `None`) aspoň 100×, aby neprošel naprázdno.

**Přetečení `i64` (oprava po code review):** posun `x + dx` i součet `a + b` u středu se
počítají přes `checked_add`. Přetečení kdekoli dá `None` pro celou odpověď (`evaluate`
a `evaluate_op` vrací `Option<Option<Point>>`: vnější `None` = přetečení, `Some(None)` =
neznámé), stejně jako v části 2. Dřív kód v debug buildu spadl a v release tiše přetekl.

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

Na našem vstupu `<answer>` (ověřeno i nezávisle v Pythonu přesnými zlomky;
přijato na adventofcode.com 8. 12. 2026).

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

### Po zjednodušení (8. 12. 2026)

Znovu všech osm benchmarků postupně, jeden po druhém, nic jiného neběželo (load average
≈ 2,8–3,6), tentokrát **po zjednodušení kódu** (viz „Zjednodušení“ na konci). Obě části, medián
criterionu; tabulka výše zůstává jako historie.

| Měření | Čas |
|---|---|
| `part_one_naive` / `part_one` | 491,8 µs / **53,05 µs** |
| parse: naivní / finální | 71,2 / 47,7 µs |
| resolve: naivní / průchody / závislosti | 402,1 / 15,42 / 5,15 µs |
| `part_two_naive` / `part_two` | 4 457 µs / **104,2 µs** |
| `solve_linear_naive` / `_ids` / `solve_linear` | 4 487 / 98,0 / 56,0 µs |

## Část 2

**Úloha:** stejný vstup, ale hledá se bod `X`. Háček: `X` **nemá žádné vlastní pravidlo**.
Na našem vstupu se vyskytuje jen jednou, a to jako *vstup* cizího pravidla
(„`W` leží mezi `C` a `X`“). Postup z části 1, který počítá jen směrem „od známých vstupů k
cíli“, ho proto nikdy nenajde. Zadání k části 2 nemá vlastní příklad a příklad z části 1 bod
`X` neobsahuje. Soubor `data/examples/07-2.txt` je proto **náš vlastní** příklad, ne převzatý
ze zadání.

### Zjištění: je potřeba řešit soustavu rovnic

Každé pravidlo je lineární rovnice pro neznámé polohy (`x` a `y` zvlášť, se stejnými
koeficienty):

| Pravidlo | Rovnice |
|---|---|
| `N is at p` | `N = p` |
| `N is d from B` | `N − B = d` |
| `N is between A and B` | `2N − A − B = 0` |

Co jsme zkusili (v Pythonu s přesnými zlomky, mimo repozitář):
1. **Dopředné šíření jako v části 1:** 236 známých bodů, `X` mezi nimi není.
2. **Šíření oběma směry** (z kterýchkoli dvou známých bodů pravidla „mezi“ dopočítat třetí,
   posun i pozpátku): 294 známých bodů, `X` pořád ne.
3. **Gaussova eliminace celé soustavy:** 790 rovnic, 891 neznámých, hodnost 790 (žádná rovnice
   není zbytečná ani v rozporu), **615 bodů je určeno jednoznačně**, mezi nimi `X`.

Proč šíření nestačí, ukazuje přímo náš vstup: pro jeden bod (říkejme mu `W`) jsou dvě pravidla,
„`W` leží mezi `C` a `X`“ a „`W` leží mezi `C` a `T`“. Ani `W`, ani `C` neznáme, ale odečtením
rovnic vyjde `X = T`. `T` se pak dá určit (také až eliminací). Takové kombinování rovnic umí
jen eliminace, ne lokální pravidla. Náš příklad `07-2.txt` je postavený přesně podle toho.

Na rozdíl od části 1 pracuje část 2 s **přesnými zlomky**: bod mezi `0,0` a `1,0` je `1/2,0`,
ne „neznámý“. Na našem vstupu má jeden z 615 určených bodů poloviční souřadnice. Výsledek
`X` musí být celé číslo, jinak `part_two` vrací `None`. Důsledek pro okrajový případ: pravidlo
„`S` je mezi `0,0` a `1,0`“ spolu s „`S` je v `7,7`“ je v části 2 **rozpor** (`None`), kdežto
v části 1 se lichý střed jen ignoruje. Na skutečném vstupu nic takového není (soustava je
bezrozporná), takže výsledek části 1 se tím nemění. Totéž platí pro pravidlo, které se
odkazuje samo na sebe s nenulovým posunem (`Z is +1,+1 from Z`): část 1 ho ignoruje, v části 2
je to rovnice `0 = 1,1`, tedy rozpor.

Rozhodnutí o významu (stejná pro naivní i optimalizovanou verzi, aby šly porovnat):
- rozpor **kdekoli** ve vstupu → `None` (jako v části 1), i když se `X` netýká;
- `X` chybí, není jednoznačně určené, nebo má zlomkové souřadnice → `None`;
- přetečení `i64` (ve zlomcích i v celočíselných posunech union-findu) → `None`, ne pád
  programu (na našem vstupu čísla nepřesáhnou ~10⁵ a jmenovatele 4).

### Zlomky: vlastní typ `Ratio`

V `Cargo.toml` není knihovna na zlomky (sekce „Solution dependencies“ je prázdná) a měnit ho
nechceme, takže `Ratio { num, den }` je
napsaný ručně (~90 řádků): vždy v základním tvaru, `den > 0`, mezivýpočet v `i128` (součin
dvou `i64` se tam vejde) a každá operace je *checked* (`checked_add`, `checked_sub`,
`checked_mul`, `checked_div` vracejí `None` při přetečení nebo dělení nulou). Názvy `add`/`sub`
by clippy hlásil jako matoucí, protože kolidují s traity `std::ops::Add` atd.

### Algoritmus (naivní: Gauss–Jordan nad jmény)

`solve_linear_naive` je přímý přepis pythonního ověřovacího skriptu:
- rovnice = `HashMap<&str, Ratio>` (jméno → koeficient) + pravá strana `[Ratio; 2]`;
- novou rovnici zredukuje všemi dosavadními pivoty; zbude-li proměnná, stane se novým pivotem
  (bere se abecedně nejmenší jméno, aby výsledek nezávisel na pořadí v `HashMap`), řádek se
  vydělí jejím koeficientem a **eliminuje se ze všech ostatních pivotních řádků** (proto
  „Jordan“: řádky jsou stále v redukovaném tvaru);
- zbude-li `0 = 0`, rovnice nic nového neříká; `0 = nenula` je rozpor;
- bod je určený právě tehdy, když jeho pivotní řádek obsahuje jen jeho samotného (všechny
  ostatní proměnné v řádku jsou volné, takže kdyby tam nějaká zbyla, hodnota by na ní závisela).

Složitost: O(rovnice × pivoty) jen na procházení pivotů při každém novém pivotu (790 × ~790),
plus hashování řetězců při každém přístupu. Paměť O(jména + výplň řádků).

### Algoritmus (finální)

1. **Parsování + interning** z části 1 (`Rules::parse`): jména jsou čísla `u32`.
2. **Union-find s posuny** (`Groups`, „weighted union-find“) pro pravidla `at` a `from`. Tato
   pravidla určují jen *rozdíly* poloh, celočíselně: pro každé jméno si pamatujeme
   kořen skupiny a posun `poloha(v) = poloha(kořen) + posun(v)`. Pravidlo `from` spojí dvě
   skupiny (nebo ověří, že posun uvnitř jedné skupiny sedí), pravidlo `at` dá skupině
   absolutní polohu („kotvu“). Komprese cest + spojování podle velikosti → skoro O(1) na
   pravidlo, žádné zlomky, žádné řádky matice. Rozpor (dva různé posuny nebo kotvy) → `None`.
3. **Jen pravidla `between` se stanou rovnicemi**, a to nad kořeny skupin:
   `2·N − A − B = 0` se přepíše na `2·kořen(N) − kořen(A) − kořen(B) = −2·posun(N) + posun(A) + posun(B)`;
   kořeny s kotvou jsou konstanty a přesunou se na pravou stranu. Na našem vstupu: 790 pravidel
   = 120 `at` + 325 `from` + 345 `between`, z 891 jmen vznikne 566 skupin, 120 z nich s kotvou.
   Eliminace tedy řeší **345 rovnic o 446 neznámých** místo 790 o 891.
4. **Řídká eliminace** (`Eliminator`): řádek = `Vec<(u32, Ratio)>` seřazený podle ID,
   pivot hledáme přes `Vec<Option<u32>>` (index, žádné hashování). Při přidávání rovnice se
   dělá jen **dopředná eliminace** (nový řádek se zredukuje staršími pivoty, staré řádky se
   nemění). Pivotní řádek tak obsahuje jen proměnné, které v době jeho vzniku pivoty nebyly,
   tedy pivoty *novějších* řádků. Na konci jedna **zpětná substituce** od nejnovějšího řádku
   ke nejstaršímu převede všechny řádky na tvar „pivot + volné proměnné“. Odčítání dvou
   seřazených řádků je jeden průchod jako u merge sortu.
5. Poloha jména = poloha kořene (kotva, nebo výsledek eliminace) + posun.

Mezikrok `solve_linear_ids` je bod 4 bez bodu 2–3: všech 790 pravidel jde jako rovnice přímo
do `Eliminator`. Slouží k měření, kolik přinesl union-find.

Na našem vstupu: 345 řádků, 362 odečtení řádků při přidávání a 356 při zpětné substituci,
odčítané dvojice řádků mají dohromady nejvýš 16 položek, po substituci mají řádky dohromady 466 položek (tedy skoro
žádná „výplň“). Čísla jsme zjistili dočasnými počitadly, která jsme pak z kódu odstranili.

**Složitost:** union-find O(pravidla · α(n)); eliminace v nejhorším případě O(n³) jako každá
Gaussova eliminace (hustá výplň), na našem řídkém vstupu prakticky lineární v počtu rovnic.
Paměť O(jména + pravidla).

**Proč dává stejný výsledek jako naivní verze:** množina určených bodů a jejich hodnoty jsou
vlastnost soustavy rovnic, ne pořadí eliminace ani volby pivotů (určený bod = jednotkový
vektor leží v řádkovém prostoru matice). Union-find jen vyřeší část rovnic dopředu, jinak
stejnou soustavu nemění. Ověřeno testem na 3 000 náhodných vstupech (viz Testy) a na
skutečném vstupu porovnáním polohy **všech** 615 určených jmen (assert v benchmarku).

### Optimalizace a proč

Časy z criterionu (medián) na skutečném vstupu. **Měřeno při paralelní zátěži** (běželo dalších
sedm agentů), takže čísla z různých běhů se porovnávají špatně. Proto ke každému kroku
uvádíme, ze kterého běhu je, a kroky 3 → 4 → 5 jsme navíc přeměřili **ablací v jednom běhu**.

**Postup** (každý řádek je jiný běh):

| Krok | `solve_linear_naive` | `solve_linear_ids` | `solve_linear` | `part_two` | load |
|---|---|---|---|---|---|
| 1. naivní (Gauss–Jordan nad `&str`) | 5 897 µs | – | – | – | ≈ 17 |
| 2. interning + řídká eliminace (`solve_linear_ids`) | 〃 | 368 | – | – | 〃 |
| 3. + union-find pro `at`/`from` (`solve_linear`) | 〃 | 〃 | 215 | 376 | 〃 |
| 4. rychlé cesty v `Ratio` (celá čísla, 64bitové gcd) | 4 571 | 144 | 75 | 134 | ≈ 14 |
| 5. znovupoužitý buffer v `row_sub`, `make_row` s jednou alokací | 4 433 | 98 | 55 | 113 | ≈ 9 |
| **finální, jeden celý běh** (`cargo bench --bench day07`) | 4 399 | 95,8 | **54,7** | **110** | ≈ 5–8 |

Kroky 1–3 jsou z jednoho běhu, ale ten byl **silně rušený**: `parse_naive` v něm naměřil 107 µs
proti ~72 µs v klidném běhu a `part_two` (376 µs) neodpovídá součtu `parse` + `solve_linear`
(53 + 215 µs). Poměry v kroku 2 (~16×) a 3 (~1,7×) jsou tedy jen orientační. Také pokles
naivní verze 5,9 → 4,6 ms mezi kroky 3 a 4 je hlavně šum, viz ablace níže.

**Ablace kroků 4 a 5 v jednom běhu** (load ≈ 2–5): dočasný přepínač v kódu vracel vybrané
části do starého stavu, po měření jsme ho odstranili. Přepínač stojí v horké smyčce sám o
sobě čas (finální varianta s ním 66,9 µs, bez něj 54,7 µs), proto platí jen poměry uvnitř
této tabulky:

| Varianta | `solve_linear` | `solve_linear_ids` | `solve_linear_naive` |
|---|---|---|---|
| původní `Ratio` (gcd vždy v `u128`) + alokace na každé odečtení (= stav po kroku 3) | 176,2 µs | 328,7 µs | 4 624 µs |
| rychlé cesty v `Ratio` + alokace (= krok 4) | 83,0 | 162,4 | 4 421 |
| **obojí (= krok 5, finální)** | **66,9** | **120,6** | 4 396 |
| jen 64bitová cesta, bez zkratky pro celá čísla (s bufferem) | 75,1 | 140,9 | 4 421 |
| jen zkratka pro celá čísla, bez 64bitové cesty (s bufferem) | 95,3 | 170,2 | 4 463 |

`part_two_naive` (celé, s parsováním) ve finálním běhu: **4 483 µs**, `part_two` **110 µs**,
tedy ~41× rychleji. `cargo time 7`: **107,3 µs** (část 1: 56,9 µs). `part_two` ≈ `parse`
(52 µs) + `solve_linear` (55 µs): polovina času je teď parsování, které se sdílí s částí 1.

Proč a co jsme se naučili:
- **Interning + řídká eliminace (krok 2), orientačně ~16×.** Naivní verze při každém novém
  pivotu prochází *všechny* dosavadní pivotní řádky (`pivots.values_mut()`), aby z nich
  proměnnou vyloučila, a každý přístup ke koeficientu je hledání v `HashMap` s řetězcovým
  klíčem (SipHash). Finální eliminace staré řádky při přidávání vůbec nemění (jen dopředná
  eliminace) a jednou na konci je dosubstituuje; řádky jsou malé seřazené `Vec`.
  (**Hypotéza:** který z těch rozdílů váží nejvíc, jsme zvlášť neměřili.)
- **Union-find (krok 3), orientačně ~1,7×.** 445 z 790 rovnic jsou `at`/`from`, tedy jen
  celočíselné posuny; union-find je vyřeší bez řádků a bez zlomků a eliminace pak má 345
  místo 790 řádků.
- **Rychlé cesty ve zlomcích (krok 4): ~2,1×** v ablaci (176 → 83 µs). Původní `Ratio` po
  každé operaci krátil zlomek přes gcd v `u128`. Přidali jsme dvě zkratky: (a) jmenovatel 1
  (celé číslo) se nekrátí vůbec, (b) když se čitatel i jmenovatel vejdou do 64 bitů, počítá se
  gcd v `u64`. Ablace ukazuje, že víc pomáhá (b): bez ní 95 µs, bez (a) 75 µs, s oběma 67 µs.
  **Hypotéza** (neměřeno zvlášť): dělení 128bitových čísel procesor neumí jednou instrukcí a
  volá knihovní funkci, kdežto 64bitové dělení je jedna instrukce. Naivní verze sdílí `Ratio`,
  ale zrychlila jen o ~4 % (4 624 → 4 421 µs): u ní převažuje práce s `HashMap`.
- **Buffer (krok 5): ~1,24×** v ablaci (83 → 67 µs). Každé odečtení řádků (718×) dřív
  alokovalo nový `Vec`; teď se zapisuje do jednoho znovupoužívaného bufferu a výsledek se s
  řádkem prohodí (`std::mem::swap`). `make_row` dřív alokoval dvakrát (pomocný vektor +
  `collect`), teď jednou. Naivní verze `make_row` ani `row_sub` nepoužívá a v ablaci se
  nezměnila (4 421 → 4 396 µs), slouží tedy jako kontrola. **Hypotéza:** zisk je ušetřená
  práce alokátoru; DHAT jsme před tímto krokem nespustili, takže počet ušetřených alokací
  nemáme změřený.

Zamítnuté / nezkoušené pokusy:
- **Šíření oběma směry** místo eliminace (v Pythonu): určí 294 bodů, ale ne `X` → pro tuto
  úlohu nestačí. Zamítnuto jako *řešení*, ne kvůli rychlosti.
- **Předalokace seznamu řádků** (`Vec::with_capacity` v `Eliminator`): ve dvou po sobě
  jdoucích bězích (s ní / bez ní) 56,5 vs 56,5 µs (`solve_linear`), tedy bez měřitelného
  rozdílu → nepřijato. Podle DHAT
  by ušetřila 7 přealokací (~32 kB z celkových alokací), ale čas to neovlivní.
- **Nezkoušeno:** předřadit dopředné šíření z části 1 (určí 236 bodů, tím by zmizela část
  rovnic `between`); pivot volit tak, aby vznikalo co nejméně výplně; místo `Ratio`
  počítat v celých číslech (řádky násobit místo dělit, „fraction-free“ eliminace). Při ~55 µs
  za eliminaci a ~52 µs za parsování by zisk byl malý.

### Testy

`cargo test --bin 07` (celkem 15 testů: 7 pro část 1, 8 pro část 2):
- `test_part_two`: vlastní příklad `07-2.txt` (`X = 10,7`, obě verze) a příklad z části 1
  (bez `X` → `None`);
- `test_part_two_own_example_all_locations`: mezivýsledky vlastního příkladu, včetně bodu, který
  vyžaduje eliminaci (dvě pravidla `between`, která se odkazují na sebe navzájem: `3P = T + 2C`)
  a bodu s poloviční souřadnicí (`W = 10, 11/2`);
- `test_part_two_backwards_and_elimination`: `X` jen pozpátku (přes `between` i přes `from`),
  `X` jen eliminací, poloviční mezivýsledek s celým `X`, `X` dopředu s opakovanými jmény a
  cyklem;
- `test_part_two_none`: `X` neurčené, `X` zlomkové, rozpor jinde, lichý střed proti `at`,
  rozpor odhalitelný jen eliminací, odkaz sám na sebe s nenulovým posunem, chybný řádek;
- `test_part_two_overflow_is_none`: řetěz 11 posunů po 9·10¹⁷ přeteče `i64` → `None` v obou
  verzích (v debug buildu bez paniky); s 10 posuny se ještě vejde;
- `test_ratio`: krácení, znaménko, dělení nulou, přetečení, mezivýsledek mimo `i64`, který se
  po krácení do `i64` vrátí (128bitová větev);
- `test_part_two_optimised_matches_naive_on_random_inputs`: 3 000 náhodných vstupů
  (generátor xorshift z části 1). Vstupy vznikají ze „skutečných“ poloh, takže alternativní
  pravidla souhlasí; přidávají se „zrcadlová“ jména, která často nemají žádné vlastní pravidlo
  (dají se určit jen pozpátku nebo eliminací), cyklus s nedefinovaným jménem, občas úmyslný
  rozpor a řádky se zamíchají. Porovnává se poloha **každého** jména mezi
  `solve_linear_naive`, `solve_linear_ids` a `solve_linear`. Test hlídá, že výsledek `Some`
  i `None` nastal aspoň 300× (skutečně 1 530 / 1 470) a že aspoň 100× bylo `X` určené, ačkoli
  dopředné šíření z části 1 ho nenajde (skutečně 904×);
- `test_part_two_matches_part_one_where_both_apply`: kde dopředné šíření z části 1 najde bod a
  soustava je bezrozporná, dává eliminace stejný bod (500 náhodných vstupů z části 1).

### Benchmark a profilování

- `cargo bench --bench day07`: navíc `solve_linear_naive`, `part_two_naive`,
  `solve_linear_ids`, `solve_linear`, `part_two`. Před měřením ověří, že `part_two` ==
  `part_two_naive` a že všechny tři řešiče dávají stejnou polohu pro každé jméno. Bez
  skutečného vstupu (gitignorovaný) měří část 1 příklad ze zadání `07.txt` a část 2 náš
  příklad `07-2.txt`, protože `07.txt` neobsahuje `X` a kontrola by selhala
  (`advent_of_code::bench_input(7, None)` / `bench_input(7, Some(2))`).
- `cargo solve 7 --dhat` (report `dhat-heap-07-part2.json`; naivní verzi jsme změřili dočasným
  přepnutím `part_two` na `part_two_naive`):

  | Verze | celkem | bloků | špička | na konci |
  |---|---|---|---|---|
  | naivní | 615 432 B | 1 137 | 311 960 B | 16 B |
  | finální | 305 120 B | 480 | 193 360 B | 16 B |

  Pozor na počítání bloků: `dhat` započítá každé zvětšení `Vec` (`realloc`) jako další blok
  na místě původní alokace.

  Odkud bajty jsou: **finální** – seznam pivotních řádků roste zdvojováním (1 + 7 přealokací,
  65 kB celkem, ve špičce 512 × 64 B = 32,8 kB); řádky rovnic z `make_row` (345 alokací +
  114 zvětšení v `row_sub`, 39 kB); dva výsledné vektory `Vec<Option<[Ratio; 2]>>` pro 891
  jmen (po 35,6 kB: hodnoty kořenů z eliminace a hodnoty všech jmen); parsování z části 1
  (34,8 + 25,3 + 19,0 kB); union-find (`anchor` 21,4 kB, `offset` 14,3 kB, `parent` a `size`
  po 3,6 kB); `pivot_of` 7,1 kB. **Naivní** – `HashMap` pivotů (198 kB, 9 zvětšení),
  `Vec` pravidel z `parse_rules` (114 kB), 790 malých `HashMap` pro rovnice (111 kB),
  výsledná `HashMap` (100 kB) a zvětšování řádků při odčítání (92 kB). Na konci zůstává
  16 B jako u části 1 (**hypotéza:** výstupní `String`, neověřeno).

### Nezávislé ověření

Pythonní skript s `fractions.Fraction` (spuštěný `python3 -I`, mimo repozitář) dělá vlastní
Gauss–Jordanovu eliminaci a navíc ověřuje:
- **zpětné dosazení:** všech 514 pravidel, jejichž body jsou všechny určené, platí přesně;
- **jednoznačnost:** přidáme-li „`X` je v odpovědi“, soustava zůstane bezrozporná; přidáme-li
  „`X` je v odpovědi + 1,0“, je v rozporu;
- **nezávislost na pořadí:** po třech náhodných zamícháních pravidel a s náhodnou volbou
  pivotů vyjde stejná množina 615 určených bodů se stejnými hodnotami.

Rust (naivní i finální verze) a Python dávají stejnou odpověď.

### Otevřené otázky

- Zadání nemá příklad pro část 2, takže výklad („`X` je jméno bodu, soustava rovnic se řeší
  přesně“) je náš. Odpovídá tomu, že `X` je ve vstupu jen jednou a jen jako vstup pravidla, a
  že soustava určí `X` jednoznačně a celočíselně. Ověří ho teprve přijetí odpovědi.
- **Hypotéza:** obrázek „velkého X“ v zadání nijak nesouvisí s rozmístěním bodů. Vykreslení
  615 určených bodů jako ASCII obrázku žádné X neukázalo, ale nijak důkladně jsme to nezkoumali.
- Odlišná sémantika lichých středů mezi částí 1 („neznámý“) a částí 2 (přesná polovina) je
  záměrná. Pokud by se odpověď ukázala jako špatná, je to první místo k přezkoumání.
- Polovina času `part_two` je parsování; další zrychlení eliminace má malý dopad.

### Výsledek

Na našem vstupu `<answer>` (naivní == finální; nezávisle ověřeno v Pythonu přesnými
zlomky; **přijato na adventofcode.com 8. 12. 2026**).

## Sdílený kód a oprava přetečení (code review, 2026-12-08)

- Fx hasher je v knihovně (`src/fx.rs`, sdílený se dnem 5), generátor xorshift pro testy
  taky (`advent_of_code::rng::XorShift`), benchmark čte vstup přes `advent_of_code::bench_input`.
- Kontrolované sčítání v části 1 (viz „Přetečení `i64`“ výše): `evaluate_op` vrací
  `Option<Option<Point>>`. Bez `#[inline(always)]` na `evaluate`, `evaluate_op`, `offset` (dnes `add`)
  a `midpoint` se mezikrok `resolve_passes` zpomalil 17,5 → 32,3 µs (hypotéza: kompilátor
  funkci přestal vkládat; strojový kód jsme nekontrolovali); s ním je rychlejší než dřív.
- Criterion, původní a nový kód střídavě hned po sobě (2 kola, µs):

  | Měření | před | po |
  |---|---|---|
  | `parse` | 50,4 / 50,0 | 50,5 / 51,1 |
  | `resolve` (finální) | 5,80 / 5,82 | 5,73 / 5,72 |
  | `resolve_passes` | 17,5 / 17,6 | 15,3 / 15,3 |
  | `resolve_naive` | 353 / 351 | 402 / 402 |
  | `part_one` | 56,9 / 56,7 | 57,0 / 57,8 |
  | `part_two` | 107,6 / 106,7 | 107,5 / 108,3 |

  Finální `part_one` a `part_two` jsou v rámci šumu (±1–2 %). Naivní `resolve_naive` je
  o ~14 % pomalejší (kontrola přetečení a `?` v hashmapové smyčce); je to jen reference.

## Zjednodušení (8. 12. 2026)

Úklid kódu bez změny odpovědí (`tests/answers.rs`: 16/16). Criterion proti uložené baseline
z téhož dne (medián, µs, nic jiného neběželo).

- Smazána duplicitní `offset` (stejná jako `add`); zůstala `add` s `#[inline(always)]`
  (viz měření výše). `Op::Between` drží `[u32; 2]`, takže `Op::inputs()` vrací řez a obě
  smyčky v `resolve` ho sdílí. `Eliminator::reduce` je jediná eliminační smyčka pro `add`
  i `solve`; `exact(point)` nahrazuje čtyři `[Ratio::int(..), Ratio::int(..)]`; 128bitové
  gcd je funkce `gcd_u128` vedle 64bitové. `Rules::id` hledá v mapách z parsování místo
  lineárního průchodu jmen; jména už oddělená mezerou se nekontrolují znovu na mezeru (jen
  poslední jméno na řádku). Testy míchají řádky přes `rng.shuffle`.
- `parse` 50,6 → 46,8, `resolve` 5,68 → 5,13, `part_one` 57,1 → 52,4, `part_two` 107,1 →
  104,3 µs. `solve_linear_ids` (mezikrok) 96,1 → 98,7 µs (+3 %, společná `reduce`;
  zkouška se sentinelem místo `Option` nic nezměnila), `solve_linear` 55,5 → 55,9 µs (šum).
