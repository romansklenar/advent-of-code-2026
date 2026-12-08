# Den 2: Fulminating Farmland

Řešení: [`src/bin/02.rs`](../src/bin/02.rs) · benchmark: [`benches/day02.rs`](../benches/day02.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

## Část 1

**Úloha:** body na trase se opakují v cyklu šesti barev `r o y g b v r o y …`. Robot stojí na
červeném bodě a program (vstup, jeden dlouhý řádek písmen) mu říká, ke kterému *nejbližšímu*
dalšímu bodu dané barvy má dojet. Sečti ujetou vzdálenost.
Příklad ze zadání `obbvb` → 1 + 3 + 6 + 1 + 5 = `16`.

### Algoritmus

Barvy očíslujeme r=0 … v=5. Z barvy `from` k barvě `to` je vzdálenost
`(to − from − 1) mod 6 + 1`: o 1–5 kroků dopředu, a stejná barva znamená celé kolo (6).
Stačí jeden průchod programem a součet vzdáleností. Složitost O(n), paměť O(1).

Pozorování: vzdálenost závisí jen na *dvou sousedních písmenech* programu (aktuální pozice je
vždy barva z předchozí instrukce), ne na celé historii.

### Optimalizace a proč

| Verze | Čas (criterion) | Co se změnilo |
|---|---|---|
| `part_one_naive` | 1,66 µs | `chars()` + `match` na písmeno + `%` a podmínka na každý krok |
| `part_one` | **0,84 µs** | dvě tabulky spočítané při kompilaci, průchod po bajtech |

- **`COLOR_INDEX: [u8; 256]`:** bajt → číslo barvy jedním čtením z paměti místo řetězu
  porovnání v `match`. Neplatné znaky mají hodnotu `INVALID`.
- **`DISTANCE: [[u8; 6]; 6]`:** vzdálenost pro každou dvojici barev. Odpadá `%` i podmínka
  „0 → 6“. Pozor: `% 6` je dělení *konstantou*, které kompilátor sám nahradí násobením a posuny
  (skutečné dělení by stálo desítky cyklů). Úspora je tedy menší, než by se zdálo.
- **Kterou část zrychlení způsobila která změna, jsme neměřili zvlášť** (bajty místo `chars()`,
  tabulka místo `match`, tabulka místo `%`). 2× zrychlení je jejich součet.
- **Tabulky jsou `const`:** spočítá je kompilátor, takže za běhu nic nestojí. V `const` bloku
  musí být smyčka `while`: `for` tam ani v Rustu 1.99 nejde (chyba E0015, ověřeno).
- **Bajty místo `chars()`:** vstup je ASCII, dekódování UTF-8 je zbytečná práce.

Zamítnuto / nezkoušeno: SIMD nebo součet přes histogram dvojic písmen. Při 0,84 µs na ~1 000
znaků (< 1 ns na znak) by se to neprojevilo.

### Testy

`cargo test --bin 02`:
- `test_part_one`: příklad `obbvb` → 16;
- `test_part_one_more_examples`: `roygbv` → 11, `vbgyor` → 30, `vvvvvv` → 35, prázdný program → 0;
  vždy pro obě verze (naivní slouží jako referenční implementace);
- `test_part_one_rejects_unknown_letters`: neznámé písmeno → `None`;
- `test_whitespace_matches_naive`: obě verze (a obě části) přeskakují jen ASCII bílé znaky;
  vertikální tabulátor `\x0b` nebo nezlomitelná mezera jsou neplatné písmeno → `None`. Dřív
  naivní verze přes `char::is_whitespace` přeskočila i Unicode mezery; po code review je stejně
  přísná jako optimalizovaná (`is_ascii_whitespace`);
- `test_distance_table`: kontrola řádků tabulky `DISTANCE`.

### Benchmark a profilování

- `cargo bench --bench day02`: viz tabulka výše. Benchmark nejdřív ověří, že obě verze dávají
  stejný výsledek.
- `cargo solve 2 --dhat`: **0 B, 0 alokací** – vše běží na zásobníku a v tabulkách.

## Sekvenční přeměření

8. 12. 2026 jsme všechny benchmarky (`cargo bench --bench dayNN`, dny 1–8) spustili postupně,
jeden po druhém (load average ≈ 2,5–4,5). Medián criterionu:

| Měření | Čas |
|---|---|
| `part_one_naive` | 1,666 µs |
| `part_one` | **0,844 µs** |

Závěry z tabulek výše platí; absolutní čísla se liší jen v jednotkách procent.

### Po zjednodušení (8. 12. 2026)

Znovu všech osm benchmarků postupně, jeden po druhém, nic jiného neběželo (load average
≈ 2,8–3,6), tentokrát **po zjednodušení kódu** (viz „Zjednodušení“ na konci). Obě části, medián
criterionu; tabulka výše zůstává jako historie.

| Měření | Čas |
|---|---|
| `part_one_naive` / `part_one` | 2,458 µs / **0,850 µs** |
| `part_two_naive` / `part_two_counts` / `part_two_histogram` | 452,97 / 5,168 / 1,404 µs |
| `part_two` | **0,843 µs** |

## Část 2

**Úloha:** písmena programu smíme libovolně přeházet (počet každé barvy zůstává). Robot má
v každém kroku dostat tu instrukci, která ho posune *nejdál* ze všech, které ještě zbývají
(chamtivé pravidlo). Spočítej, kolik takto přeskládaný program ujede, opět ze startu na
červené. Příklad ze zadání `rybryb` → `rrbbyy` → `32`; další příklady `vrvbvg` → 33,
`groovyyoyo` → 55, `roygbvroygbvroygbv` → 103.

Náš vstup: <redacted> instrukcí, barvy r, o, g, b, v (žlutá v něm není).

### Algoritmus (finální: uzavřený vzorec)

Ze stojící barvy `p` je nejdál zase barva `p` (celé kolo, 6), pak `p − 1` (5), `p − 2` (4) atd.
Plyne z tabulky `DISTANCE`: vzdálenost je 6 minus to, o kolik barev je cíl *za* námi.

1. Robot stojí na červené, takže nejdřív spotřebuje **všechny** červené instrukce (každá 6).
2. Když dojdou, nejdál je nejbližší barva *za* ním, která ještě zbývá. Na ni dojede za
   `6 − mezera` a zase spotřebuje všechny její instrukce (každá další 6).
3. Barva, ze které odešel, už je prázdná, takže se k ní nikdy nevrátí. Robot tedy projde barvy
   jen jednou, v pořadí r → v → b → g → y → o, a prázdné přeskočí. Přes červenou už znovu neprojde.

Každá instrukce tedy stojí 6, kromě přechodů mezi skupinami. Jejich mezery se sečtou na
vzdálenost od červené dozadu k poslední navštívené barvě, tedy k té nejnižší ne-červené barvě
`c` (o=1 … v=5), která v programu je:

> **výsledek = 6 · n − (6 − c)**, nebo **6 · n**, když program obsahuje jen červené.

Kontrola na příkladech: `rybryb` má n = 6 a nejnižší barvu y (c = 2), tedy 36 − 4 = 32.
`groovyyoyo` má n = 10 a o (c = 1), tedy 60 − 5 = 55. Náš vstup obsahuje oranžovou:
6 · <redacted> − 5 = **<answer: see data/answers.txt>**.

Stačí tedy znát **počet instrukcí** a **které barvy se vyskytují**. Ani přeskládaný program
nepotřebujeme sestavit. Složitost O(n) (jeden průchod kvůli počtu a kontrole písmen), paměť O(1).

### Optimalizace a proč

Všechny verze jsou v kódu (`pub`), testy i benchmark ověřují, že dávají stejný výsledek.
Časy jsou mediány criterionu z **jednoho** běhu `cargo bench --bench day02`. Paralelně při tom
běželo dalších sedm agentů (load average ≈ 15–17), takže absolutní čísla jsou zašuměná a
porovnávat má smysl jen verze mezi sebou v rámci tohoto běhu.

| Krok | Funkce | Čas | Složitost | Co se změnilo |
|---|---|---|---|---|
| 1. naivní | `part_two_naive` | 459 µs | O(n²) | doslovná simulace: před každým krokem projde všechny zbývající instrukce, vybere nejvzdálenější a odebere ji (`swap_remove`) |
| 2. histogram + simulace | `part_two_counts` | 12,3 µs | O(6n) | místo seznamu jen počty barev; v každém kroku zkusí nejvýš 6 barev od nejvzdálenější |
| 3. vzorec nad histogramem | `part_two_histogram` | 2,13 µs | O(n) | žádná simulace, jen `6·n − (6 − c)`; samotné počítání histogramu (`color_counts`) trvá 1,95 µs |
| 4. **finální:** vzorec nad bitovou maskou | `part_two` | **1,15 µs** | O(n) | místo histogramu jen 6bitová maska viděných barev a počet |

Pro srovnání `part_one` ve stejném běhu: 1,12 µs. Finální část 2 je tedy stejně rychlá jako
část 1: obě dělají jeden průchod vstupem s tabulkou `COLOR_INDEX`.

Proč a co jsme se naučili:
- **Krok 1 → 2 (≈ 37×):** naivní verze dělá pro každou z n instrukcí průchod všemi zbývajícími,
  tedy zhruba n²/2 porovnání. Histogram má jen 6 přihrádek, takže výběr v jednom kroku
  stojí nejvýš 6 pokusů. Lepší datová struktura, stejný algoritmus.
- **Krok 2 → 3 (≈ 6×):** pozorování, že chamtivý robot projde každou barvu jen jednou, odstraní
  simulaci úplně. Zůstane jen načtení vstupu. Lepší algoritmus porazí mikrooptimalizaci.
- **Krok 3 → 4 (≈ 1,9×):** vzorec nepotřebuje počty jednotlivých barev, jen jestli se barva
  vyskytuje. `seen |= 1 << barva` a `total += 1` jsou operace v registrech. Nejnižší
  ne-červená barva je nejnižší nastavený bit nad červenou (`(seen >> 1).trailing_zeros()`).
  *Hypotéza* (strojový kód jsme nekontrolovali): u histogramu `counts[barva] += 1` čte a zapisuje
  paměť, a když jde za sebou víc stejných barev, každý přičtený údaj musí počkat na předchozí
  zápis (závislost store → load). U masky taková závislost není. Ve dřívějším, také zašuměném
  běhu vyšla maska 0,91 µs vs. histogram 2,48 µs, takže rozdíl se opakuje.
- **Kontrola vstupu zůstala:** neznámé písmeno → `None` jako v části 1. Bez kontroly by šlo
  vzít jen délku vstupu a hledat jednotlivé barvy (např. `memchr`), ale vzdali bychom se
  odhalení vadného vstupu. **Nezkoušeli jsme**, bylo by to rychlejší jen hypoteticky a
  při ~1 µs to nemá praktický význam.

Zamítnuté pokusy: v pravém smyslu žádný. Histogram (krok 3) fungoval, jen ho překonala
maska (krok 4). Zůstal v kódu jako mezikrok pro benchmark.

### Testy

`cargo test --bin 02` (11 testů, z toho 6 pro část 2). Testy části 2 kromě posledního ověřují
všechny čtyři verze (`part_two`, `part_two_histogram`, `part_two_counts`, `part_two_naive`):
- `test_part_two`: příklad ze zadání v `data/examples/02-2.txt` (čte se přes
  `read_file_part("examples", DAY, 2)`) → 32;
- `test_part_two_more_examples`: zbylé tři příklady ze zadání (33, 55, 103);
- `test_part_two_edge_cases`: prázdný program a jen bílé znaky → 0; jen červené (`rrr` → 18);
  jediná instrukce `o` → 1 a `v` → 5; bílý znak uprostřed; neznámé písmeno a velké `R` → `None`;
- `test_part_two_matches_naive_on_all_short_programs`: **všechny** programy délky 0–6 z šesti
  barev (55 987 programů), rychlé verze se musí shodnout s naivní. Pokrývá to bez náhody i
  programy bez červené, s jedinou barvou nebo s chybějícími barvami;
- `test_part_two_matches_naive_on_long_program`: deterministický pseudonáhodný program o 2 000
  písmenech (sdílený generátor `advent_of_code::rng::XorShift`, bez další závislosti v
  `Cargo.toml`);
- `test_color_counts`: histogram a odmítnutí neznámého znaku.

### Ověření výsledku

- Na skutečném vstupu dávají všechny čtyři verze `<answer>` (benchmark to před měřením ověřuje
  `assert_eq!`).
- Nezávislý skript v Pythonu (mimo repozitář, spuštěný `python3 -I`) doslovně simuluje
  chamtivé pravidlo nad seznamem zbývajících písmen, ověří čtyři příklady ze zadání a na
  vstupu vrátí také `<answer>`.
- Ruční výpočet vzorcem: 6 · <redacted> − 5 = <answer: see data/answers.txt>.

### Benchmark a profilování

- `cargo bench --bench day02`: měří `part_two_naive`, `part_two_counts`, `color_counts`,
  `part_two_histogram` a `part_two` (viz tabulka výše). Před měřením ověří, že všechny verze
  části 2 dávají stejný výsledek.
- `cargo time 2`: část 1 i část 2 shodně 1,2 µs.
- `cargo solve 2 --dhat`: `dhat-heap-02-part2.json` ukazuje **0 B v 0 alokacích**. Finální verze
  si pamatuje jen masku a počítadlo na zásobníku. (Naivní verze by alokovala `Vec<usize>`
  se zbývajícími barvami, odhadem <redacted> × 8 B. To je výpočet, ne měření: DHAT
  profiluje jen `part_two`.)

### Otevřené otázky

- Hypotéza o závislosti store → load u histogramu (krok 3 vs. 4) není ověřená pohledem do
  strojového kódu ani profilerem.
- Časy jsou z běhu pod velkou zátěží. Hlavní pořadí (naivní ≫ histogram + simulace ≫ vzorec)
  je jednoznačné, poměr kroků 3 a 4 je potřeba potvrdit sekvenčním přeměřením.

### Výsledek

Na našem vstupu `<answer>` (přijato na adventofcode.com 8. 12. 2026).

## Zjednodušení (8. 12. 2026)

Úklid kódu bez změny odpovědí (`tests/answers.rs`: 16/16). Criterion proti uložené baseline
z téhož dne (medián, µs, nic jiného neběželo).

- Tři smyčky (`part_one`, `color_counts`, `part_two`) a `parse_colors` sdílí klasifikátor
  `colors()`: iterátor `Option<u8>` po bajtech (bílé znaky přeskočí, neznámý znak = `None`).
  Testy části 2 volají jednu funkci `assert_part_two`, která kontroluje všechny čtyři verze;
  dvě ručně psané smyčky zmizely. Dlouhý náhodný program generuje `XorShift`.
- `part_one` 0,842 → 0,846, `part_two` 0,844 → 0,844 (beze změny).
