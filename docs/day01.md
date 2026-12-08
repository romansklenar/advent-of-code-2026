# Den 1: Dusty Shed

Řešení: [`src/bin/01.rs`](../src/bin/01.rs) · benchmark: [`benches/day01.rs`](../benches/day01.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

## Část 1

**Úloha:** vstup je seznam celočíselných ID, jedno na řádek. Najdi tři nejčastější ID a vrať jejich součin.
Na příkladu ze zadání: 57 (6×), 43 (5×), 76 (4×) → `186276`.

### Algoritmus

1. **Parsování** (`parse_ids`): jeden průchod přes bajty vstupu. Číslice se skládají do čísla
   (`n = n * 10 + číslice`, s kontrolou přetečení), konec řádku číslo uloží. Mezery a tabulátory
   kolem čísla se tolerují, cokoli jiného (písmeno, druhé číslo na řádku) vrátí `None`.
2. **Počítání výskytů:**
   - ID menší než `DENSE_LIMIT` (65 536): pole `counts[id] += 1`, index = ID.
   - Větší ID: hashovací mapa (`FxHashMap<u64, u32>`, do 8. 12. 2026 std `HashMap`), výsledné
     dvojice se seřadí podle ID.
3. **Výběr tří nejčastějších** (`top_three`): jeden průchod se třemi „sloty“ seřazenými podle
   počtu. Nový kandidát vytlačí třetí slot a probublá nahoru (max. 2 prohození). Při shodě
   počtů vyhrává menší ID, protože páry jdou vzestupně podle ID a přepisuje se jen při *ostře* vyšším počtu.
4. **Součin** s `checked_mul`; přetečení `u64` skončí panikou se zprávou, ne tichým `None`.

**Složitost:** O(n + m), kde n = počet řádků a m = největší ID (pole), resp. O(n + k log k)
pro k různých ID u větve s `HashMap`. Paměť O(n + m).

### Optimalizace a proč

Měřeno `cargo time 1` na skutečném vstupu (2 018 řádků, ID 100–998):

| Verze | Čas | Co se změnilo |
|---|---|---|
| 1. první verze | 59,5 µs | `lines()` + `str::parse` + `HashMap` + seřazení všech dvojic |
| 2. pole + výběr bez řazení | **17,1 µs** | ruční parsování po bajtech, `counts` jako pole, `top_three` |
| 3. pokus: `lines()` + `trim` + `parse` | 38–44 µs | přísnější vstup, ale pomalejší → zamítnuto |
| 4. finální | **17,1 µs** | přísný parser jedním průchodem po bajtech |

Proč to pomohlo:
- **`HashMap` → pole:** hashování (SipHash) a náhodný přístup do paměti stojí víc než přímé
  `counts[id]`. ID jsou malá, pole má ~1 000 prvků a vejde se do L1 cache.
- **Bez řazení:** stačí tři nejlepší, takže jeden průchod O(m) místo řazení O(m log m).
- **Ruční parsování:** `lines()` hledá konce řádků, `trim` řeší Unicode bílé znaky a
  `str::parse` kontroluje znaménka a chyby obecně. Jeden průchod po bajtech dělá jen to nutné.
- **Proč zůstala větev s `HashMap`:** zadání nezaručuje, že ID jsou malá. Obrovské ID by
  znamenalo obrovské pole, proto nad `DENSE_LIMIT` jde obecná cesta.

### Testy

`cargo test --bin 01`. Testy části 1 běží pro obě verze, `part_one` i `part_one_naive`
(první přímočará verze doplněná po code review: `HashMap` počtů, seřazení podle počtu sestupně
a pak podle ID vzestupně, součin prvních tří; čte řádky stejně přísně jako `parse_ids`, takže
odmítne i `+5`, které by `str::parse` přijal):
- `test_part_one`: příklad ze zadání → `186276`;
- `test_part_one_sparse_ids`: velká ID (větev s `HashMap`) a shoda na třetím místě → vyhraje menší ID;
- `test_part_one_needs_three_ids`: méně než tři různá ID, písmeno, dvě čísla na řádku, `+5`,
  prázdný vstup → `None`; mezery, tabulátory, `\r\n` a prázdné řádky projdou;
- `test_optimised_matches_naive_on_generated_inputs` (viz část 2) porovnává i `part_one`
  s `part_one_naive`.

### Benchmark a profilování

- `cargo bench --bench day01` (criterion): `parse_ids` 12,6 µs, `part_one` 17,5 µs. Zhruba
  ¾ času zabere parsování, samotné počítání je levné. Od code review měří i `part_one_naive`
  a před měřením ověří, že dává stejný výsledek jako `part_one`: 73,1 µs vs. 14,6 µs
  (2026-12-08, ~5×; odpovídá řádku „1. první verze“ v tabulce, i když tahle naivní verze je
  rekonstrukce, ne původní kód).
- `cargo solve 1 --dhat`: 20 140 B ve 2 alokacích, na konci 0 B (nic neuniká):
  vektor ID (2 018 × 8 B = 16 144 B) + pole počtů (999 × 4 B = 3 996 B).
  Report pro tuto část je v `dhat-heap-01-part1.json` (prohlížeč: https://nnethercote.github.io/dh_view/dh_view.html).

### Otevřené otázky

- Zadání neříká, co při shodě počtů na třetím místě. Na našem vstupu shoda nenastala
  (7, 6, 6, pak 5). Pokud by nastala, volíme menší ID.

## Sekvenční přeměření

8. 12. 2026 jsme všechny benchmarky (`cargo bench --bench dayNN`, dny 1–8) spustili postupně,
jeden po druhém (load average ≈ 2,5–4,5). Medián criterionu:

| Měření | Čas |
|---|---|
| `parse_ids` | 12,54 µs |
| `part_one` | **17,20 µs** |

Závěry z tabulek výše platí; absolutní čísla se liší jen v jednotkách procent.

### Po zjednodušení (8. 12. 2026)

Znovu všech osm benchmarků postupně, jeden po druhém, nic jiného neběželo (load average
≈ 2,8–3,6), tentokrát **po zjednodušení kódu** (viz „Zjednodušení“ na konci). Obě části, medián
criterionu; tabulka výše zůstává jako historie.

| Měření | Čas |
|---|---|
| `part_one_naive` / `part_one` | 73,13 µs / **14,56 µs** |
| `part_two_naive` / `part_two_sorted` / `part_two` | 68,32 / 28,01 / **14,60 µs** |
| `parse_ids` | 12,50 µs |

## Část 2

**Úloha:** stejný seznam ID, tentokrát najdi tři *nejméně* častá ID (z těch, která v seznamu
opravdu jsou) a vrať jejich součin. Na příkladu ze zadání: 55 (1×), 45 (2×), 78 (3×) → `193050`.

Náš vstup: 500 různých ID. Nejméně časté jsou 208 a 527 (po 1×) a 103 (2×), další ID mají
už 3 výskyty. Na hranici třetího místa tedy shoda nenastala a výsledek nezávisí na tom,
jak shody řešíme.

### Algoritmus

Část 2 sdílí s částí 1 parsování i počítání, liší se jen výběr:

1. **Parsování:** stejné `parse_ids` jako v části 1.
2. **Počítání** (`count_ids`, nově společné pro obě části): pole `counts[id]` pro ID pod
   `DENSE_LIMIT`, jinak `HashMap` a seřazení dvojic. Funkce vrací iterátor dvojic `(id, počet)`
   vzestupně podle ID a **vynechává ID s počtem 0**. To je pro část 2 zásadní: v poli `counts`
   je spousta indexů (např. 0–99), které ve vstupu nejsou, a s počtem 0 by jinak „vyhrála“
   jako nejméně častá.
3. **Výběr tří nejméně častých** (`bottom_three`): zrcadlo `top_three`. Od zjednodušení
   (8. 12. 2026) je to přímo `top_three` nad „zrcadlenými“ počty `u32::MAX − počet`: menší
   počet tak dostane větší hodnotu a vyhraje. Nový kandidát vstoupí jen s *ostře* lepší
   hodnotou, takže při shodě počtů vyhrává menší ID, stejně jako v části 1.
4. **Součin** (`product`, společný): `checked_mul`, přetečení skončí panikou.

Méně než tři různá ID → `None` (stejně jako v části 1).

**Složitost:** stejná jako v části 1, O(n + m) pro pole (n = počet řádků, m = největší ID),
O(n + k log k) pro větev s `HashMap` (k různých ID). Paměť O(n + m).

**Změna v části 1:** počítání se z `part_one` přesunulo do `count_ids` a součin do `product`,
aby je obě části sdílely. Chování je stejné (testy části 1 prochází, odpověď `<answer>`
se nezměnila) a DHAT ukazuje stejné alokace jako předtím (20 140 B ve 2 blocích).

### Optimalizace a proč

Všechny tři verze jsou v kódu (`pub`), testy i benchmark ověřují, že dávají stejný výsledek.

| Verze | Funkce | Co dělá |
|---|---|---|
| 1. naivní | `part_two_naive` | `lines()` + `trim` + `str::parse` + `HashMap` + seřazení všech dvojic podle (počet, ID) |
| 2. zamítnutý pokus | `part_two_sorted` | `parse_ids`, seřazení všech ID, počítání úseků stejných hodnot (`chunk_by`), `bottom_three` |
| 3. **finální** | `part_two` | `parse_ids` + pole počtů (`count_ids`) + `bottom_three` |

**Měření (criterion, skutečný vstup).** Pozor: měřeno 8. 12. 2026 souběžně s dalšími sedmi
agenty, load average 9–33 (stroj silně vytížený). Mediány téže funkce se mezi běhy lišily
až 2,7×. Proto uvádíme rozsah mediánů z osmi běhů a zvlášť poslední dva běhy, které byly
nejklidnější (load ≈ 9, úzké intervaly). Pořadí naivní > řadicí > finální platilo v sedmi
bězích z osmi; jednou (load ≈ 17) vyšla finální verze pomaleji než řadicí, s nepřekrývajícími
se intervaly, což přičítáme vytížení. Ani jeden běh tedy není plně spolehlivý.

| Verze | Poslední 2 běhy (load ≈ 9) | Rozsah mediánů (8 běhů) | Poměr k finální (poslední 2 běhy) |
|---|---|---|---|
| `part_two_naive` | 73,4 / 70,4 µs | 70–160 µs | ≈ 4,6× |
| `part_two_sorted` | 29,0 / 28,8 µs | 28–77 µs | ≈ 1,9× |
| `part_two` | **15,2 / 15,9 µs** | 15–36 µs | 1× |

Poměr naivní/finální se přes všechny běhy pohyboval zhruba mezi 2,7× a 9,6×. Pro představu:
před úpravou (load ≈ 4) vyšlo `parse_ids` 12,6 µs a `part_one` 17,3 µs. `cargo time 1`
(release, víc vzorků) dal pro obě části shodně 16,2 µs. Spolehlivá čísla dodá sekvenční přeměření.

Proč (vysvětlení jsou **hypotézy**, jednotlivé kroky jsme zvlášť neměřili):
- **Naivní → finální (≈ 4–5×):** stejné důvody jako v části 1. `lines()` + `str::parse` dělají
  obecnou práci navíc a `HashMap` hashuje každé ID (SipHash), kdežto `counts[id] += 1` je jedno
  sčítání v poli, které se vejde do L1 cache. Řazení 500 dvojic navíc nahrazuje jeden průchod
  se třemi sloty. Část času naivní verze nejspíš padne i na postupné zvětšování `HashMap`
  (realokace a přehashování), protože do ní vkládáme bez `with_capacity`.
- **Proč zamítnuto řazení (`part_two_sorted`):** nápad byl ušetřit pole počtů, protože po
  seřazení leží stejná ID vedle sebe a počty jsou délky úseků. Řazení 2 018 čísel je ale
  O(n log n), zatímco pole počtů je O(n + m) s m ≈ 1 000. Parsování je v obou verzích stejné,
  takže rozdíl ≈ 13–14 µs připisujeme řazení (samotné řazení jsme zvlášť neměřili). Výhodu by řazení mělo jen tehdy, kdyby
  ID byla obrovská a pole nepoužitelné; na to už máme větev s `HashMap`.
- **Sdílené `count_ids` s iterátorem `zip(...).chain(...).filter(...)`:** obě větve (pole /
  `HashMap`) vrací stejný typ iterátoru, aniž by bylo nutné `Box<dyn Iterator>` (alokace a
  dynamické volání). Prázdný `Vec` nealokuje, takže nepoužitá větev nic nestojí.
  *Hypotéza:* `filter` a `chain` přidávají na prvek jednu podmínku navíc, což je u ~1 000 prvků
  zanedbatelné. Vytížení stroje nedovolilo rozdíl v `part_one` před/po změně spolehlivě změřit
  (17,3 µs před při load ≈ 4, 14,7–23 µs po při load 17–33).

### Testy

`cargo test --bin 01` (7 testů, z toho 4 pro část 2). Testy části 2 běží pro všechny tři verze:
- `test_part_two`: příklad ze zadání → `193050` (zároveň hlídá, že ID s počtem 0 se nepočítají);
- `test_part_two_ties_and_small_inputs`: přesně tři různá ID; shoda na třetím místě → menší ID;
  velká ID (větev s `HashMap`) se shodou tří ID; méně než tři různá ID a prázdný vstup → `None`;
- `test_part_two_rejects_bad_input`: písmeno, dvě čísla na řádku → `None` (jen pro finální
  verzi, naivní `str::parse` je v něčem benevolentnější, např. přijme `+5`);
- `test_optimised_matches_naive_on_generated_inputs`: 300 pseudonáhodných vstupů (vlastní LCG,
  bez knihovny `rand`): malý rozsah ID (spousta shod), rozsah 100–999 jako skutečný vstup
  a ID kolem `DENSE_LIMIT` (obě větve). Finální i „řadicí“ verze se musí shodnout s naivní
  (a od code review i `part_one` s `part_one_naive`).

### Benchmark a profilování

- `cargo bench --bench day01`: před měřením ověří, že `part_two`, `part_two_sorted`
  a `part_two_naive` dávají na vstupu stejný výsledek, pak měří `parse_ids`, `part_one`
  a všechny tři verze části 2. Výsledky viz tabulka výše.
- `cargo solve 1 --dhat`: část 2 alokuje 20 140 B ve 2 blocích, na konci 0 B. Je to stejné jako v části 1:
  vektor ID 2 018 × 8 B = 16 144 B (kapacita `input.len() / 4`) + pole počtů 999 × 4 B = 3 996 B.
  Výběr tří nejméně častých nealokuje nic. Report: `dhat-heap-01-part2.json`.

### Otevřené otázky

- Zadání neříká, co při shodě počtů na hranici třetího místa. Volíme menší ID (jako v části 1);
  na našem vstupu shoda nenastala (1, 1, 2, pak 3).
- Zadání výslovně neříká, že se počítají jen ID ze seznamu. Bereme to jako samozřejmé, jinak
  by úloha neměla smysl (ID s 0 výskyty je nekonečně mnoho) a příklad by nevyšel.

### Výsledek

Na našem vstupu `<answer>` (= <redacted>), přijato na adventofcode.com 8. 12. 2026. Ověřeno dvěma způsoby:
naivní a finální verze (a řadicí pokus) dávají stejný výsledek a nezávislý skript
v Pythonu (`collections.Counter`, seřazení podle (počet, ID)) dal také `<answer>`
a na příkladu `193050`.

## Zjednodušení (8. 12. 2026)

Úklid kódu bez změny odpovědí (`tests/answers.rs`: 16/16). Criterion proti uložené baseline
z téhož dne (medián, µs, nic jiného neběželo).

- `bottom_three` je teď `top_three` nad počty `u32::MAX − počet` (stejné pravidlo pro shody,
  méně kódu). Větev pro velká ID používá `FxHashMap` místo std `HashMap`. Test s náhodnými
  vstupy bere sdílený `advent_of_code::rng::XorShift` místo vlastního LCG.
- `part_one` 14,64 → 14,68, `part_two` 14,70 → 14,73 (v šumu; reálný vstup jde polem, ne mapou).
- Nezkoušeno: sloučení parsování a počítání do jedné smyčky (volitelný bod; parsování je
  12,5 ze 14,7 µs, ale zjednodušení to není).
