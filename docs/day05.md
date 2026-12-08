# Den 5: Rhythmic Factory

Řešení: [`src/bin/05.rs`](../src/bin/05.rs) · benchmark: [`benches/day05.rs`](../benches/day05.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

## Část 1

**Úloha:** displej mikrovlnky ukazuje na začátku `0`. Vstup je řádek tlačítek, každé dělá
s číslem na displeji jednu operaci:

- `[A]` připíše cifry A na konec (displej s `0` se přepíše na A);
- `[*A]` násobí, `[/A]` celočíselně dělí (zaokrouhlení dolů);
- `[A->B]` nahradí v desítkovém zápisu každý výskyt A za B (i `0` má cifru 0, takže
  `[0->8]` z nuly udělá 8; z `10` s `[1->0]` vznikne „00“, tedy 0);
- `[oct]` přepíše číslo na jeho osmičkový zápis, čtený jako desítkové číslo (123 → 173);
- `[bksp]` smaže poslední cifru (z jednociferného čísla je 0).

Hledáme součet všech **různých** čísel, která jdou získat nejvýš třemi stisky.

Náš vstup: 9 tlačítek (jedno `[A->B]` s nulou, žádné víceciferné vzory). Bez slučování
duplicit by šlo o 1 + 9 + 81 + 729 = 820 hodnot, různých je ale jen **94** a největší je 999.
Po úrovních přibývá 3, 15 a 75 nových hodnot (mnoho tlačítek na nule nic nezmění).

### Algoritmus

Prohledávání do šířky (BFS) po úrovních: `frontier` jsou hodnoty nově objevené v minulé
úrovni, každou zkusíme stisknout každým tlačítkem a výsledek, který ještě nebyl vidět, přidáme
do další úrovně. Hodnoty, které už jsme viděli, znovu nerozvíjíme (*prořezávání*): co jde
získat z nich, jsme už získali dřív nebo stejně brzy.

Finální verze (`part_one` → `parse_ops` + `sum_reachable`):

1. **Parsování** rovnou do výčtu `Op` (bez mezikroku přes řetězce): `[A]` si pamatuje číslo A
   a `10^délka(A)`, takže připsání je `hodnota · 10^délka + A` (zachová i úvodní nuly, např.
   `3` a `[05]` → 305). `[/0]` nikdy nic nevyrobí, parser ho vynechá.
2. **Stisk** (`apply`) je čistá aritmetika na `u64` s kontrolou přetečení (`checked_*`):
   - `[oct]` (`octal_as_decimal`): po 3 bitech (`value & 7`, `value >> 3`) skládá cifry
     s řády 1, 10, 100, …;
   - `[A->B]` (`replace_digits`): cifry čísla do pole na zásobníku (`[u8; 20]`), projde je
     zleva jako `str::replace` (nepřekrývající se výskyty) a rovnou skládá výsledek.
3. **Množina viděných hodnot** (`Seen`): bitmapa pro hodnoty pod 4 096 (512 B, jedna
   bitová operace) a pro větší hodnoty hash set s jednoduchým Fx hasherem.
4. Součet se počítá průběžně při prvním objevení hodnoty; dva buffery úrovní se střídají
   (`mem::swap`) a další úroveň si předem rezervuje `frontier.len() × počet tlačítek` míst.

**Složitost:** O(P · H · T · c), kde P = počet stisků (3), H = počet různých hodnot (94),
T = počet tlačítek (9) a c = počet cifer (`[oct]`, `[A->B]`); u nás 171 stisků místo 819
bez prořezávání. Paměť O(H) + bitmapa 512 B.

### Optimalizace a proč

Časy z criterionu (medián, µs) na skutečném vstupu, **měřeno pod zátěží** (paralelně běžely
další 4 agenti, load average ~4–7). Absolutní čísla jsou proto zašuměná; kroky jsme
porovnávali vždy v rámci jednoho běhu criterionu (běh se dvakrát zopakoval se stejným pořadím).
Každý řádek mění **jednu věc** oproti předchozímu; řádky 0–6 měří jen prohledávání bez
parsování.

| Krok | čas (µs) | Co se změnilo |
|---|---|---|
| 0. naivní (`reachable`) | 9,19 | `format!`/`to_string`/`parse` na `u128`, std `HashSet` (SipHash) |
| 1. aritmetika místo řetězců | 5,98 | stisk bez alokací, pořád `u128` + SipHash |
| 2. `u64` místo `u128` | 5,08 | `checked_*` na `u64` |
| 3. Fx hasher místo SipHash | 2,65 | jedna rotace, xor a násobení na hodnotu |
| 4. sdílené buffery + průběžný součet | 2,57 | žádný nový `Vec` na úroveň, žádný průchod množinou na konci |
| 4b. (odbočka) hash set předalokovaný na 256 | 1,76 | bez přealokací tabulky |
| 5. bitmapa + Fx pro velké hodnoty | 1,28 | malé hodnoty bez hashování (místo 4/4b) |
| 6. **finální:** `reserve` další úrovně | **1,03** | jedna alokace na úroveň místo postupného růstu |

Parsování (ns): `parse_buttons` (naivní, `String` v každém tlačítku) 355 · přes `Button`
a pak na `Op` 550 · přímo do `Op` 326–402 (jiný běh) · přímo do `Op` s `Vec::with_capacity` **247**.

**Celé `part_one`: 10,3 µs → 1,33 µs (≈ 7,8×).** `cargo time 5`: 1,4 µs; jedno studené
spuštění `cargo solve 5 --release`: 18,8 µs.

Proč a co jsme se naučili:
- **Řetězce (krok 1, −35 %)**: každý `format!`, `to_string` a `replace` alokuje na haldě
  (DHAT: 131 ze 157 alokací naivní verze jsou právě tyhle krátké řetězce) a `parse` musí
  řetězec znovu projít. Aritmetika pracuje jen v registrech.
- **`u64` místo `u128` (krok 2, −15 %)**: procesor má 64bitové registry, `u128` se skládá ze
  dvou a hlavně dělení `u128` (`/ 10`, `% 10` v `[bksp]` a při rozkladu na cifry) je volání
  knihovní funkce (`__udivti3`), ne jedna instrukce. *Že to je hlavní příčina, je hypotéza;
  strojový kód jsme nekontrolovali.*
- **Hasher (krok 3, −48 %)**: nejvýraznější krok. Výchozí `HashSet` v Rustu používá SipHash,
  který je navržený tak, aby útočník nemohl podstrčit klíče se stejným hashem (HashDoS).
  Pro naše vlastní čísla to nepotřebujeme; Fx hash (z překladače `rustc`) je pár instrukcí.
  Externí crate (`rustc-hash`, `ahash`) jsme nepřidávali, Fx hasher má 15 řádků v řešení.
- **Předalokace (4b, 6)**: tabulka hash setu i `Vec` při růstu alokují nové místo a kopírují.
  Hash set předalokovaný na 256 prvků ušetřil ~0,8 µs; `reserve` pro další úroveň
  (horní mez = velikost úrovně × počet tlačítek) ~0,25 µs a 6 alokací.
- **Bitmapa (krok 5)**: hodnoty jsou malé (max 999), takže „viděl jsem x?“ je jeden bit
  v poli `u64`: `small[x / 64] & (1 << x % 64)`. Žádný hash, žádné porovnávání. Velké hodnoty
  (≥ 4 096) jdou do Fx setu, takže řešení funguje obecně; na našem vstupu se Fx set nikdy
  nepoužije (a nic nealokuje). Práh 4 096 je laděný na tenhle vstup.
- **Parser**: tlačítka jdou rovnou na `Op` bez mezikroku `String`. `Vec::with_capacity(délka/4 + 1)`
  je bezpečná horní mez (každé tlačítko má aspoň 3 znaky + oddělovač), takže vektor nikdy
  nepřealokuje.

### Zamítnuté pokusy

| Pokus | čas (µs) | Proč ne |
|---|---|---|
| bez prořezávání: všech 820 hodnot, pak `sort_unstable` + `dedup` | 8,54 | 819 stisků místo 171 + řazení; prořezávání je důležitější než rychlá množina |
| `Vec` s lineárním hledáním (`contains`) | 2,21 | 94 hodnot se lineárně prohledá rychle (porazí Fx bez předalokace, 2,57), ale bitmapa je rychlejší |
| bitmapa pro hodnoty pod 2^16 (8 kB) | 1,43 vs. 1,38 | rozdíl v rámci šumu; zvolili jsme menší 2^12 (512 B), méně paměti k vynulování |

### Rozdíly proti naivní verzi (mimo náš vstup)

Obě verze dávají stejný výsledek na všech testovaných vstupech. Liší se jen u extrémních čísel:
- naivní verze počítá v `u128` a hodnotu, která se nevejde, tiše zahodí; optimalizovaná
  vrátí `None` (odpověď nejde spočítat), jakmile se kterákoli hodnota nevejde do `u64`.
  Když se hodnota nevejde do `u64`, ale do `u128` ano, vrátí `None` obě (součet se nevejde).
- `[*A]` a `[A]` s číslem nad `u64::MAX` optimalizovaný parser odmítne (naivní je přijme).
- `[/A]` s A nad `u64::MAX` dá vždy 0, parser ho proto převede na `[*0]`.

> **Pozor na část 2.** Optimalizovaná verze počítá jen v `u64` (horní mez ≈ 1,8 × 10¹⁹).
> V části 1 to nevadí, největší dosažitelná hodnota je 999. Pokud ale část 2 přidá víc
> stisků nebo větší čísla a `cargo solve 5` vypíše `✖` místo odpovědi, příčinou je
> nejspíš přetečení `u64` (`apply` vrátí `None`), ne chyba jinde. Pak ověřit přes
> `part_one_naive` (`u128`), nebo optimalizovanou verzi převést zpět na `u128`
> (podle měření ~15 % pomalejší, viz krok 2). Naivní verze ale také není bezpečná:
> hodnoty nad `u128` tiše zahodí a když se součet nevejde do `u64`, vrátí `None` taky.

### Testy

`cargo test --bin 05` (11 testů):
- `test_part_one`: příklad ze zadání (`4268`) pro obě verze;
- `test_reachable_example_values`: všech 22 hodnot příkladu (naivní BFS);
- `test_optimised_matches_naive_on_random_buttons`: 500 náhodných sad 1–8 tlačítek z 24
  (všechny druhy, víceciferné vzory, úvodní nuly, `[/0]`, dělitel nad `u64::MAX`), plus všech
  24 najednou se 3 i 4 stisky (4 stisky dají hodnoty nad 4 096, takže se otestuje i Fx set).
  Náhodná čísla dává vlastní mini generátor xorshift, bez crate `rand`;
- `test_apply_matches_press`: každé tlačítko na hodnotách 0–2 999 a blízko `u64::MAX` dává
  totéž co řetězcová verze `press`;
- `test_replace_digits_matches_string_replace`: proti `to_string().replace().parse()` pro
  11 × 11 vzorů (`0`, `00`, `007`, `45`, …) a hodnoty 0–1 999 i u `u64::MAX`;
- `test_octal_as_decimal_matches_format`: proti `format!("{:o}")` pro 0–99 999, mocniny dvou
  a hraniční případy (19 osmičkových sedmiček se ještě vejde, 20 už ne);
- `test_edge_cases_from_statement`: `[0->8]` na 0, `[1->0]` na 10, `[05]`, `[bksp]` na 0,
  přetečení `u64` → `None`;
- `test_seen_bitmap_and_hash_set`: vkládání pod prahem, na prahu i nad ním;
- `test_press_examples_from_statement`, `test_parse_rejects_unknown_buttons` (obě verze parseru).

### Benchmark a profilování

- `cargo bench --bench day05`: `part_one_naive`, `part_one`, oba parsery a stejné
  prohledávání (`sum_reachable_with`) se třemi množinami: `search_siphash` 4,78 µs,
  `search_fxhash` 2,30 µs, `search_bitmap` 1,03 µs (poslední běh, pod zátěží). Před měřením
  ověří, že všechny varianty dávají stejný výsledek jako naivní verze. Mezikroky 1, 2 a 4b
  z tabulky výše v kódu nezůstaly (byly jen pro měření).
- `cargo solve 5 --dhat` (report `dhat-heap-05-part1.json`):

| verze | celkem | alokací | špička (t-gmax) |
|---|---|---|---|
| naivní | 10 810 B | 157 | 5 334 B v 11 blocích |
| optimalizovaná bez `reserve` | 3 388 B | 16 | 2 292 B v 8 blocích |
| **finální** | **2 516 B** | **10** | 2 436 B v 8 blocích |

Odkud se alokace berou:
- **naivní:** růst `Vec` úrovní 4 544 B / 10, růst tabulky `HashSet<u128>` 4 332 B / 6,
  `Vec<Button>` 1 344 B / 3, a krátké řetězce při stisku: připsání 36, nahrazení 76
  (`to_string` + `replace`), osmičková soustava 19, plus 6 `String` v tlačítkách;
- **finální:** `Vec<Op>` 624 B (13 míst × 48 B, `Op` je velký kvůli dvěma `Vec` v `Replace`),
  bitmapa 512 B, 4 × 1 B cifry vzorů `[A->B]`, a 4 buffery úrovní 8 + 72 + 216 + 1 080 B
  (`reserve` 1, 9, 27 a 135 míst). Fx set nealokuje vůbec.

Špička je u finální verze o něco vyšší než bez `reserve`, protože rezervujeme horní mez
(135 míst) místo skutečných 75.

### Otevřené otázky

- `Op::Replace` drží cifry ve dvou `Vec<u8>` (4 malé alokace a 48 B na `Op`). Pole pevné
  délky na zásobníku by je odstranilo; parser je ale jen ~0,25 µs, takže přínos odhadujeme
  na desítky ns (neměřeno).
- Kroky 1 a 2 vysvětlujeme cenou alokací a dělení `u128`; vygenerovaný strojový kód ani
  profil po instrukcích jsme nekontrolovali.
- Čísla jsou měřená pod paralelní zátěží; vedoucí agent je přeměří sekvenčně.

### Výsledek

Na našem vstupu `<answer>` (zatím neodesláno).

## Sekvenční přeměření

Tabulky výše vznikly pod zátěží (pět agentů měřilo souběžně). 8. 12. 2026 jsme všechny
benchmarky (`cargo bench --bench dayNN`, dny 1–8) spustili znovu postupně, jeden po druhém
(load average ≈ 2,5–4,5). Medián criterionu:

| Měření | Čas |
|---|---|
| `part_one_naive` | 9,46 µs |
| `part_one` | **1,26 µs** |
| `parse_buttons` / `parse_ops` | 348 ns / 235 ns |
| prohledávání: SipHash / Fx / bitmapa | 4,70 / 2,29 / 1,02 µs |

Závěry z tabulek výše platí; absolutní čísla se liší jen v jednotkách procent.

## Část 2

Odemkne se až po odeslání správné odpovědi na část 1.
