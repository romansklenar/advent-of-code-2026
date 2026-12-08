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

`cargo test --bin 05` (10 testů pro část 1; s částí 2 celkem 16, viz níže):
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

**Úloha:** stejná tlačítka, ale stisků může být libovolně mnoho. Displej má jen **čtyři
cifry**: tlačítko, po kterém by číslo bylo větší než 9 999, neudělá nic (displej zůstane).
Hledáme součet všech různých čísel, která jdou vůbec získat.

Klíčové pozorování: možných stavů displeje je jen 10 000 (0–9 999). Úloha je tedy
**dosažitelnost v grafu** s 10 000 vrcholy, kde z každého vrcholu vede hrana pro každé
tlačítko. Počet stisků už nehraje roli, stačí projít všechno, kam se dá dojít.

Náš vstup: z 10 000 hodnot jde dosáhnout **8 652**, nejvzdálenější potřebuje 12 stisků,
4 586 z nich je ≥ 4 096 (to je důležité pro množinu `Seen` z části 1, viz níže).

**Přetečení:** varování z části 1 (`u64`) tu neplatí. Každá uložená hodnota je ≤ 9 999
a součet nejvýš 0 + 1 + … + 9 999 = 49 995 000, takže `Option<u64>` stačí s obrovskou
rezervou. Když `apply` vrátí `None` (výsledek se nevejde do `u64`), je to v části 2 prostě
další „tlačítko nic neudělá“: co se nevejde do `u64`, je určitě větší než 9 999. Proto se
tu `None` **nešíří** otazníkem (`?`) jako v `sum_reachable_with`, ale jen se přeskočí.

### Algoritmus

- **Naivní** (`part_two_naive` → `reachable_bounded`): BFS po úrovních jako v části 1
  (řetězcové `press` na `u128`, std `HashSet`), jen bez limitu stisků: běží, dokud vznikají
  nové hodnoty, a výsledky nad 9 999 zahodí (`press(..).filter(|&v| v <= max)`).
- **Optimalizovaná** (`part_two` → `parse_ops` + `sum_reachable_bounded`):
  1. stisk je aritmetický `apply` z části 1 (na `u64`);
  2. místo BFS po úrovních **DFS se zásobníkem** (`Vec` + `pop`): pořadí návštěv je jedno,
     zajímá nás jen *která* čísla jsou dosažitelná, takže stačí jeden `Vec` místo dvou úrovní;
  3. množina viděných hodnot je **bitmapa přesně na 10 000 hodnot** (157 × `u64` = 1 256 B);
  4. zásobník má předem kapacitu 10 000 (každá hodnota se na něj dostane nejvýš jednou,
     takže nikdy nepřealokuje);
  5. `[A->B]` s jednocifernými A i B (u nás obě taková tlačítka) má **rychlou cestu**
     `replace_digit`: cifry bere zprava přes `% 10` a `/ 10` a rovnou skládá výsledek, bez
     pole cifer a bez porovnávání vzoru. Obecné vzory jdou dál přes `replace_digits_general`
     (původní kód z části 1).

**Složitost:** O(V · T · c), kde V ≤ 10 000 je počet dosažitelných hodnot (u nás 8 652),
T počet tlačítek (9) a c ≤ 4 počet cifer. Tedy ~78 000 stisků. Paměť O(V): bitmapa 1,25 kB
a zásobník 80 kB.

### Optimalizace a proč

Criterion, medián, skutečný vstup. **Pozor:** měřeno pod zátěží (paralelně běží další agenti,
load average 5–15). Porovnávat má smysl jen řádky ze stejného běhu; všechny řádky 0–5 jsou
ze stejného (posledního) běhu, jen čísla „před rychlou cestou“ níže pocházejí z dřívějších běhů.
Vedoucí agent benchmarky přeměří sekvenčně.

| Krok | čas | Co se změnilo |
|---|---|---|
| 0. naivní `part_two_naive` | 3,24 ms | řetězce + `u128` + SipHash, BFS po úrovních |
| 1. `apply` + DFS + std `HashSet` (SipHash) | 1,21 ms | aritmetika místo řetězců, jeden zásobník |
| 2. Fx hasher místo SipHash | 586 µs | levnější hash |
| 3. `Seen` z části 1 (bitmapa < 4 096 + Fx) | 478 µs | polovina hodnot bez hashování |
| 4. bitmapa na všech 10 000 hodnot | 348 µs | žádné hashování vůbec |
| 5. **finální** `part_two` (včetně parsování) | **344 µs** | stejné jako 4 + `parse_ops` (~0,25 µs) |

Rychlá cesta pro `[A->B]` (krok 5 v algoritmu), měřeno v **jednom** běhu jako jedno tlačítko
na všech hodnotách 0–9 999 (`apply_all_values/*` vs. `replace_general_all_values/*`):

| tlačítko `[A->B]` | obecná verze | rychlá cesta |
|---|---|---|
| první | 218 µs | 50 µs |
| druhé | 226 µs | 50 µs |

Celé `part_two` před zavedením rychlé cesty: 688 µs, po ní 504 µs (dva různé běhy, load ~15
a ~12, tedy jen orientačně); v posledním běhu (load ~5–10) 344 µs. **Celkem ≈ 9,4× rychlejší
než naivní verze** (3,24 ms → 344 µs, stejný běh). `cargo time 5`: 358 µs; jedno studené
`cargo solve 5 --release`: 392 µs.

Proč:
- **Řetězce (krok 1):** naivní verze alokuje při skoro každém stisku (DHAT níže: ~60 000
  krátkých řetězců). Aritmetika běží v registrech.
- **Hash set → bitmapa (kroky 2–4):** hodnot je málo a jsou malé, takže „viděl jsem x?“ je
  jeden bit. SipHash je nejdražší (odolný proti útokům, tady zbytečně), Fx je levnější, ale
  pořád hashuje a hledá v tabulce. `Seen` z části 1 má bitmapu jen do 4 096 (práh laděný na
  část 1, kde největší hodnota byla 999), takže 4 586 hodnot z 8 652 jde stejně do Fx setu.
  Proto vlastní bitmapa přesně na rozsah displeje; `Seen` jsme kvůli části 1 neměnili.
- **Rychlá cesta `[A->B]` (4,4×):** profil po tlačítkách ukázal, že dvě tlačítka `[A->B]`
  stála dohromady ~440 µs na 10 000 hodnot, tedy víc než všech sedm ostatních tlačítek
  (každé 19–24 µs). Obecná verze plní pole cifer, pak pro každou pozici porovnává řez
  (`starts_with`) a skládá výsledek. Pro jednu cifru stačí jeden průchod `% 10` / `/ 10`
  (*hypotéza:* dělení konstantou 10 překladač nahradí násobením, strojový kód jsme nekontrolovali). Rychlá cesta platí i pro část 1
  (`replace_digits` ji volá sám), odpověď části 1 se nemění (testy ji porovnávají s obecnou
  verzí i s `str::replace`). Ve stejném běhu: `part_one` 1,05 µs, `search_bitmap` 0,81 µs
  (v sekvenčním přeměření výše, ještě bez rychlé cesty, 1,26 a 1,02 µs; jiný běh, jen orientačně).
- *Hypotéza:* zbytek času (~130 µs ze 344 µs) připadá na samotné prohledávání (bitmapa,
  zásobník, nepředvídatelné větve), protože součet cen jednotlivých tlačítek přepočtený na
  8 652 hodnot dává ~215 µs. Neověřeno profilerem po instrukcích.

### Zamítnuté pokusy

| Pokus | čas | Proč ne |
|---|---|---|
| std `HashSet` (SipHash) | 1,21 ms | 3,5× pomalejší než bitmapa |
| `FxHashSet` | 586 µs | 1,7× pomalejší než bitmapa; hashuje a alokuje tabulku |
| `Seen` z části 1 (bitmapa < 4 096 + Fx) | 478 µs | víc než polovina hodnot je nad prahem; práh jsme neměnili, aby se neměnila část 1 |
| obecné `replace_digits_general` pro jednociferné vzory | 218–226 µs / 10 000 stisků | 4,4× pomalejší než rychlá cesta |

Neměřili jsme (otevřené): BFS po úrovních místo DFS a menší kapacitu zásobníku (viz DHAT).

### Rozdíly proti naivní verzi

Obě verze dávají stejný výsledek na všech testovaných vstupech. Rozdíl je jen v parseru:
`[A]` s 20+ ciframi nebo `[*A]` s A mezi `u64::MAX` a `u128::MAX` optimalizovaný parser odmítne, takže
`part_two` vrátí `None`, kdežto naivní verze takové tlačítko jen nikdy nestiskne (výsledek by
se na displej nevešel). Test to dokumentuje. Na našem vstupu (jen jednociferná čísla) to
nehraje roli.

### Testy

`cargo test --bin 05`: 16 testů, z toho pro část 2:
- `test_part_two`: příklad ze zadání (stejná tlačítka jako v části 1) pro obě verze;
- `test_part_two_display_limit_from_statement`: zdvojení 4 096 → 8 192 → nic; `[1] [*2]`
  proti množině spočítané jednoduchým výčtem přímo v testu;
- `test_part_two_edge_cases`: tlačítka, která z 0 nic nevyrobí (`[bksp]`, `[*5] [/3]`,
  `[/0] [0->0]`), všech deset cifer (dosažitelné je všech 0–9 999), tlačítka větší než
  displej (`[12345]`, `[*10^14]`, hodnota z nezávislého Python skriptu), přetečení `u64`
  uvnitř `apply` (= nic nedělá) a zdokumentovaný rozdíl parseru u `[A]` s 21 ciframi;
- `test_part_two_optimised_matches_naive_on_random_buttons`: 200 náhodných sad 1–6 tlačítek
  z 24 (stejný `POOL` jako v části 1) a všech 24 najednou;
- `test_part_two_bounded_search_with_other_bounds`: jiné meze displeje (0, 1, 9, 63, 64, 99,
  999, 4 095, 4 096, 12 345), hlídá okraje bitmapy;
- `test_replace_digit_fast_path_matches_general`: rychlá cesta proti obecné verzi pro všech
  100 dvojic cifer na 0–99 999 a na 1 000 největších `u64` (přetečení).
  `test_replace_digits_matches_string_replace` navíc kontroluje i obecnou verzi.

**Nezávislé ověření:** krátký Python skript (mimo repozitář, `python3 -I`, velká čísla,
operace přímo nad řetězci podle zadání, BFS) dává 4 268 a 35 332 647 na příkladu, <answer: see data/answers.txt>
v části 1 a **<answer: see data/answers.txt>** v části 2, stejně jako obě Rust verze.

### Benchmark a profilování

- `cargo bench --bench day05`: skupina `day05_part2` měří `part_two_naive`, `part_two`, totéž
  DFS se čtyřmi množinami (`search2_siphash`, `search2_fxhash`, `search2_seen_4096`,
  `search2_bitmap`), každé tlačítko vstupu na všech 10 000 hodnotách (`apply_all_values/*`)
  a obecnou verzi `[A->B]` (`replace_general_all_values/*`). Před měřením ověří, že naivní
  verze, `part_two` i všechny čtyři množiny dávají stejný výsledek.
- `cargo solve 5 --dhat` (report `dhat-heap-05-part2.json`):

| verze | celkem | alokací | špička (t-gmax) |
|---|---|---|---|
| naivní (dočasně zapojená do `part_two`) | 1 335 282 B | 60 664 | 500 502 B v 11 blocích |
| **finální** | **81 884 B** | **7** | 81 884 B v 7 blocích |

Odkud se alokace berou:
- **naivní:** růst tabulky `HashSet<u128>` 557 016 B / 12, růst `Vec` úrovní 435 200 B / 79,
  a hlavně ~60 500 krátkých řetězců z `format!`, `to_string` a `replace` při stiscích
  (~340 kB), plus `Vec<Button>` 1 344 B / 3;
- **finální:** zásobník 80 000 B (10 000 × `u64`, předem rezervovaný), bitmapa 1 256 B,
  `Vec<Op>` 624 B a 4 × 1 B cifry dvou tlačítek `[A->B]`. Žádná alokace během prohledávání.

### Otevřené otázky

- Zásobník je předimenzovaný (80 kB na horní mez 10 000 hodnot). Menší rezervace nebo `u16`
  místo `u64` (hodnoty ≤ 9 999) by ušetřily paměť; vliv na čas jsme neměřili.
- Nejednoznačnost „víc než čtyři cifry“ u výsledků s úvodními nulami (např. `[A]` s A = `0005`):
  bereme číselnou hodnotu > 9 999. Na našem vstupu ani v příkladu žádné víceciferné číslo
  s úvodní nulou není, takže na odpověď to vliv nemá.
- Dělení nulou (`[/0]`) zadání nepopisuje; obě verze ho berou jako „nic neudělá“.
- Podíl samotného prohledávání na čase (~130 µs) je odhad, ne měření.

### Výsledek

Na našem vstupu `<answer>` (zatím neodesláno).
