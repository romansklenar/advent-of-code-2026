# Den 3: Foggy Forest

Řešení: [`src/bin/03.rs`](../src/bin/03.rs) · benchmark: [`benches/day03.rs`](../benches/day03.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

## Část 1

**Úloha:** mapa je mřížka stromů (`#`) a země (`.`). Spočítej čtverce zarovnané s mřížkou
(strany vodorovně a svisle, libovolná velikost), které mají strom ve všech čtyřech rozích.
Zadání má 10 malých příkladů, např. plná mřížka 5×5 má 16 + 9 + 4 + 1 = `30` čtverců.

Náš vstup: 141 × 141, 1 332 stromů (≈ 6,7 % políček), v řádcích dohromady 7 013 dvojic stromů.

### Algoritmus (finální: dvojice stromů v řádku)

1. **Parsování** (`Forest::parse`) do bitových masek: každý řádek = `⌈šířka/64⌉` čísel `u64`,
   bit `c` = strom ve sloupci `c`.
2. **Počítání** (`count_squares_pairs`): dva stromy ve stejném řádku ve sloupcích `c1 < c2`
   jsou horní hranou právě jednoho možného čtverce se stranou `s = c2 − c1`. Ten existuje,
   když řádek o `s` níž má strom v `c1` i `c2`, což jsou dvě čtení bitu.
3. Sloupce stromů v řádku se čtou přímo z masky: nejnižší nastavený bit (`trailing_zeros`),
   pak ho smažeme (`rest & (rest − 1)`). Projdou se tak jen stromy, ne všechna políčka.
4. Sloupce v řádku jdou vzestupně, takže jakmile by spodní řádek vypadl z mapy, vnitřní
   smyčka končí (`break`).

**Složitost:** O(Σ stromů_v_řádku²), tedy počet dvojic stromů v řádcích (zde 7 013). Paměť:
jen bitové masky (řádky × ⌈šířka/64⌉ × 8 B) a jeden znovu používaný buffer.

### Optimalizace a proč

Časy z criterionu (µs) na skutečném vstupu. Naivní verze slouží jen jako reference v testech a benchmarku;
první `part_one` používal bitset (krok 2), jedno studené spuštění `cargo solve 3 --release` trvalo 120 µs.

| Krok | parse | počítání | celkem | paměť (DHAT) | Co se změnilo |
|---|---|---|---|---|---|
| 1. naivní (`count_squares_naive`) | 21,0 | 67,6 | ≈ 89 (součet) | – | každý strom × každá velikost strany, 3 kontroly rohů |
| 2. bitset dvojic řádků (`count_squares`) | 21,0 | 59,6 | 81 | – | `popcount(both & (both >> s))` |
| 3. dvojice stromů (`count_squares_pairs`) | 34,8 | 7,5 | 42 | – | jiný algoritmus + parser po bajtech (pomalejší!) |
| 4. parser po řádcích a 64bajtových blocích | 24,4 | 7,4 | 32 | – | `all` + `fold` po blocích |
| 5. SWAR: 8 políček v jednom `u64` | 11,3 | 8,0 | 19,4 | 17,7 kB / 20 alokací | násobení sbírá bity |
| 6. předalokace + počítání `#` | 14,4 | 7,4 | 21,8 | 6,6 kB / 3 alokace | méně alokací, ale průchod navíc |
| 7. **finální:** jen bitové masky | **9,7** | **8,9** | **18,7** | **4,5 kB / 2 alokace** | sloupce stromů se čtou z masek |

Proč a co jsme se naučili:
- **Bitset (krok 2) skoro nepomohl.** Zpracuje 64 sloupců naráz, ale projde *všech* ~9 900
  dvojic řádků (horní, spodní). Naivní verze přeskakuje prázdná políčka, a mapa je řídká.
  Lepší algoritmus porazí mikrooptimalizaci.
- **Dvojice stromů (krok 3) jsou 9× rychlejší** v počítání: práce odpovídá počtu dvojic
  stromů (7 013), ne velikosti mapy.
- **Parser po bajtech (krok 3) byl pomalejší** než `lines()`: v každém bajtu několik podmínek
  (začátek řádku, délka, druh znaku) a index s násobením.
- **Po řádcích a blocích (krok 4):** kontrola znaků (`all(...)`) a skládání masky (`fold`)
  pro celý řádek najednou. V kroku 5 se kontrola změnila na `filter(...).count()` (bez
  předčasného ukončení). Předpokládáme, že takové smyčky bez větvení kompilátor převede na SIMD
  instrukce; vygenerovaný strojový kód jsme ale **nekontrolovali**, je to hypotéza, ne ověřený fakt.
- **SWAR (krok 5)**, tedy „SIMD v jednom registru“: `#` = 0x23 a `.` = 0x2E se liší nejnižším
  bitem. 8 bajtů načteme jako jedno `u64`, maskou `0x0101…01` necháme jen nejnižší bity a
  vynásobením konstantou `0x0102_0408_1020_4080` se těch 8 bitů sejde v horním bajtu
  součinu. Jedno násobení místo osmi posunů. Trik jsme si předem ověřili v Pythonu na
  náhodných datech a v Rustu ho hlídá test `test_row_mask_matches_cell_by_cell`.
- **Předalokace (krok 6):** DHAT ukázal 20 alokací, protože vektory při růstu realokují.
  Dopředné spočítání `#` je zredukovalo na 3, ale samotný průchod navíc stál víc (+3 µs), než
  kolik realokace ušetřily. Méně alokací ≠ automaticky rychlejší, vždy měřit.
- **Finální krok 7:** seznam sloupců stromů vůbec neukládat a číst ho z masek do jednoho
  znovu používaného bufferu. Parser dělá méně práce (9,7 µs) a paměť klesla na 2 alokace.
  Počítání je o ~1,5 µs pomalejší (sloupce se vyčítají při každém průchodu), celkově je to
  ale nejlepší verze.
- **`as_chunks::<8>()`** (místo `chunks_exact(8)`, doporučil `clippy`) vrací pole `[u8; 8]`
  pevné délky, takže `u64::from_le_bytes` nepotřebuje `try_into().unwrap()` ani kontrolu mezí.

### Testy

`cargo test --bin 03`:
- `test_part_one`: příklad s 5 čtverci (`data/examples/03.txt`);
- `test_part_one_all_examples`: všech 10 map ze zadání, pro všechny tři algoritmy;
- `test_bitset_matches_naive_across_word_boundaries`: mapa 130 × 130, čtverce přes hranice
  64bitových slov; všechny tři algoritmy se musí shodnout s naivní verzí;
- `test_row_mask_matches_cell_by_cell`: SWAR trik vs. obyčejný výpočet pro různé délky;
- `test_parse_rejects_bad_maps`: nestejně dlouhé řádky, neznámý znak, prázdný vstup, `\r\n`.

### Benchmark a profilování

- `cargo bench --bench day03`: měří `parse`, všechny tři algoritmy počítání a celé `part_one`.
  Před měřením ověří, že se algoritmy na skutečném vstupu shodují.
- `cargo solve 3 --dhat`: 4 536 B ve 2 alokacích, na konci 0 B: bitové masky
  142 × 3 × 8 B = 3 408 B (odhad počtu řádků je o jeden vyšší) + buffer se sloupci 141 × 8 B = 1 128 B. Report: `dhat-heap-03-part1.json`.

### Výsledek

Na našem vstupu `<answer>` čtverců (přijato na adventofcode.com 8. 12. 2026).

## Sekvenční přeměření

8. 12. 2026 jsme všechny benchmarky (`cargo bench --bench dayNN`, dny 1–8) spustili postupně,
jeden po druhém (load average ≈ 2,5–4,5). Medián criterionu:

| Měření | Čas |
|---|---|
| `Forest::parse` | 9,43 µs |
| `count_squares_naive` | 73,4 µs |
| `count_squares` (bitset) | 59,4 µs |
| `count_squares_pairs` | 7,83 µs |
| `part_one` | **17,38 µs** |

Závěry z tabulek výše platí; absolutní čísla se liší jen v jednotkách procent.

### Po zjednodušení (8. 12. 2026)

Znovu všech osm benchmarků postupně, jeden po druhém, nic jiného neběželo (load average
≈ 2,8–3,6), tentokrát **po zjednodušení kódu** (viz „Zjednodušení“ na konci). Obě části, medián
criterionu; tabulka výše zůstává jako historie.

| Měření | Čas |
|---|---|
| `Forest::parse` | 9,65 µs |
| `count_squares_naive` / bitset / `pairs` | 60,9 / 63,2 / 8,87 µs |
| `part_one` | **18,84 µs** |
| `count_rotated_naive` / `pairs` / `masks` | 3 285 / 733 / 302 µs |
| `part_two` | **312,9 µs** |

## Část 2

**Úloha:** stejná mapa, ale teď se počítají čtverce v *libovolném natočení*: stačí, aby
čtyři stromy tvořily vrcholy čtverce, strany nemusí být vodorovné a svislé. Vrcholy leží
v políčkách, takže strana je vektor celých čísel, např. „2 doprava, 1 dolů“. Zadání má
8 příkladů, mimo jiné plnou mřížku 7 × 7 se `196` čtverci.

### Klíčová myšlenka: každý čtverec spočítat právě jednou

Strany čtverce obejdeme jako čtyři vektory, každý je předchozí otočený o 90°. Z nich má
**právě jeden** tvar `(a, b)` = „`a` sloupců doprava, `b` řádků dolů“ s `a ≥ 1` a `b ≥ 0`
(otočení o 90° posune vektor do dalšího kvadrantu). Pro strom `p` = (řádek `r`, sloupec `c`)
a takový vektor jsou ostatní rohy:

- `(r + b, c + a)`: konec strany,
- `(r + a, c − b)`: konec kolmé strany (vektor otočený o 90°: `(−b, a)`),
- `(r + a + b, c + a − b)`: protější roh.

Když tedy pro každý strom zkusíme každé `(a, b)` s `a ≥ 1`, `b ≥ 0`, najdeme každý čtverec
přesně jednou (z jeho „levého horního“ rohu), bez dělení výsledku a bez množiny už nalezených.
Čtverce zarovnané s mřížkou jsou případ `b = 0`, proto část 2 ≥ část 1.

Hranice mapy: `b ≤ c` (levý roh), `a + b < výška − r` (spodní roh), `a < šířka − c` (pravý roh).

### Algoritmy

1. **Naivní (`count_rotated_naive`):** každý strom × každé `(a, b)` v mezích × 3 čtení bitu.
   O(stromů × velikost²); na našem vstupu ≈ 2,4 milionu kontrol.
2. **Dvojice stromů (`count_rotated_pairs`):** pro strom `p` a posun `b` nejsou kandidáty
   všechna `a`, ale jen stromy v řádku `r + b` vpravo od `c`. Čteme je z bitové masky řádku
   stejným trikem jako v části 1 (`trailing_zeros`, `rest & (rest − 1)`), sloupce rostou,
   takže jakmile by čtverec vypadl z mapy, končíme (`break 'words`, pojmenovaný `break`
   ukončí vnější smyčku). Každý kandidát pak potřebuje dvě čtení bitu. Na vstupu
   174 146 kandidátů (místo 2,4 milionu).
3. **Tři pohledy na mapu (`count_rotated_masks`, finální):** pro pevné `p` a `b` se při
   zvětšování `a` ostatní tři rohy pohybují po přímkách:
   - `(r + b, c + a)` po **řádku** `r + b`,
   - `(r + a, c − b)` dolů po **sloupci** `c − b`,
   - `(r + a + b, c + a − b)` po **diagonále** (rozdíl řádek − sloupec je pro všechna `a`
     stejný, `r − c + 2b`).

   Mapu si proto uložíme třikrát jako bitové řetězce: po řádcích (už máme), po sloupcích
   (bit = řádek) a po diagonálách „↘“ (bit = řádek). Z každého vezmeme 64 bitů od správného
   místa (funkce `window`, posun přes hranici dvou `u64`), uděláme `řádek & sloupec & diagonála`
   a `count_ones()` rovnou spočítá čtverce pro 64 hodnot `a` naráz. Nakonec maskou odřízneme
   `a`, která by vypadla z mapy. Na vstupu 65 671 dvojic (strom, `b`) a 76 174 kroků smyčky, každý čte
   3 okna (bez větvení podle jednotlivých kandidátů).

**Složitost finální verze:** O(stromů × výška × ⌈velikost / 64⌉) plus jednorázové sestavení
masek sloupců a diagonál O(stromů). Paměť: 3 sady bitových masek, každá ≈ (počet čar) ×
⌈výška / 64⌉ × 8 B.

### Optimalizace a měření

Criterion, skutečný vstup, **jeden běh pro všechny verze** (`cargo bench --bench day03`), medián.
Pozor: měřeno, zatímco na stroji paralelně pracovalo dalších 7 agentů (load average 14–25),
takže absolutní čísla jsou hodně zašuměná; porovnávat má smysl jen poměry uvnitř jednoho běhu.
Druhý (dřívější) běh pro kontrolu je ve 4. sloupci; proběhl ještě před úpravou smyčky
v `count_rotated_pairs` kvůli `clippy` (pojmenovaný `break`, stejný algoritmus).

| Krok | počítání | `part_two` celkem | 2. běh (počítání) | Co se změnilo |
|---|---|---|---|---|
| 1. naivní (`count_rotated_naive`) | 4,03 ms | – | 7,45 ms | strom × každé `(a, b)` × 3 kontroly |
| 2. dvojice stromů (`count_rotated_pairs`) | 1,18 ms | – | 0,79 ms | kandidáti jen ze stromů v řádku |
| 3. **finální:** tři masky (`count_rotated_masks`) | **0,70 ms** | **0,95 ms** | **0,43 ms** | 64 hodnot `a` jedním AND + popcount |

`cargo time 3` (ve stejné zátěži): část 2 **534 µs**, část 1 25 µs. `part_two` zahrnuje i
`Forest::parse` (≈ 10 µs); rozdíl 0,70 vs. 0,95 ms je tedy pravděpodobně hlavně šum (hypotéza).

Proč a co jsme se naučili:
- **Naivní verze je pomalá kvůli dvěma rozměrům vektoru.** V části 1 měl čtverec jednu
  velikost strany, tady `(a, b)`, takže na strom připadá v průměru ~1 800 vektorů místo ~49 velikostí strany.
- **Dvojice stromů (3–9× rychlejší, podle běhu):** práce odpovídá počtu stromů, které
  připadají v úvahu (174 tisíc), ne počtu vektorů (2,4 milionu). Pořád ale každý kandidát
  znamená dvě náhodná čtení bitu a hodně špatně předvídatelných větví (strom ano/ne).
- **Tři masky (dalších ~1,7–1,8× v obou bězích):** stejnou práci dělá po 64 kusech
  bitovými operacemi, bez větví podle dat. Cena: dvě další kopie mapy (sloupce, diagonály)
  a skládání oken přes hranici slov. Že rozhoduje právě odstranění větví, je **hypotéza**
  (neměřili jsme čítače procesoru, např. `perf`/Instruments).

**Zamítnuté / nezkoušené nápady:**
- *Dvojice stromů jako hlavní řešení:* správné a jednodušší, ale ve stejném běhu pomalejší
  než masky; ponecháno jako `pub fn` pro testy a benchmark (podobně jako `count_squares` v části 1).
- *Celé řádky pro každý vektor `(a, b)`* (rozšíření bitsetu z části 1: `řádek(r) & posun(řádek(r + b), a)
  & …` pro všechny `r`): ≈ 10 000 vektorů × ~70 řádků × 3 slova × 3 posuny, odhadem několik
  milionů operací. Nezkoušeli jsme, protože už bitset v části 1 prohrál s algoritmem, který
  prochází jen stromy (odhad, ne měření).
- *Množina bodů (`HashSet`) a všechny dvojice stromů jako úhlopříčka nebo strana:* O(stromů²)
  ≈ 890 tisíc dvojic s hashováním. Použili jsme to jen jako nezávislou kontrolu v Pythonu, ne v Rustu.

### Ověření výsledku

- Naivní, párová i masková verze dávají na skutečném vstupu stejné číslo (benchmark to před
  měřením ověřuje `assert_eq!`).
- Nezávislý skript v Pythonu (mimo repozitář) s **jiným algoritmem**: každá dvojice stromů jako
  *úhlopříčka*; ze středu a poloviny úhlopříčky otočené o 90° dopočítá další dva rohy a hledá je
  v množině; každý čtverec má 2 úhlopříčky, proto výsledek / 2. Dává také `<answer>` a sedí na
  příkladech ze zadání (6, 6, 5, 196, 1).

### Testy

`cargo test --bin 03` (část 2):
- `test_part_two`: příklad `data/examples/03.txt` (mřížka 3 × 3 stromů): 4 malé + 1 velký
  zarovnaný čtverec + 1 natočený („kosočtverec“ přes středy stran) = `6`, spočítáno ručně
  (zadání pro tuto mapu číslo části 2 neuvádí);
- `test_part_two_all_examples`: všech 8 map ze zadání části 2, naivní, párová i masková verze;
- `test_part_two_full_grid_formula`: plná mapa n × n má n²(n² − 1) / 12 čtverců (vzorec sedí
  na příklad ze zadání: 7 × 7 → 196), ověřeno pro n = 1…12;
- `test_part_two_fast_versions_match_naive_on_generated_maps`: vygenerované obdélníkové mapy
  (vysoké i široké, přes 64 i 128 sloupců, jeden řádek, jeden sloupec, a 135 × 130 se čtverci
  s `a ≥ 65`, které potřebují druhé 64bitové okno), všechny verze = naivní a část 2 ≥
  část 1; prázdný vstup → `0`, neplatný znak → `None`.

Příklady jsou v kódu jako konstanta `EXAMPLES_PART_TWO` (stejně jako `EXAMPLES` z části 1),
ne v souborech `data/examples/03-2.txt`.

### Profilování (DHAT)

`cargo solve 3 --dhat` → `dhat-heap-03-part2.json`: **14 664 B ve 4 alokacích**, na konci 0 B:

| Alokace | Velikost |
|---|---|
| bitové masky řádků (`Forest::parse`, odhad 142 řádků × 3 slova × 8 B) | 3 408 B |
| masky sloupců (141 × 3 × 8 B) | 3 384 B |
| masky diagonál (281 × 3 × 8 B) | 6 744 B |
| buffer se sloupci stromů v řádku (141 × 8 B) | 1 128 B |

Oproti části 1 (4 536 B, 2 alokace) přibyly jen dvě kopie mapy navíc.

### Otevřené otázky

- Masková verze dělá pro každou dvojici (strom, `b`) až 3 okna i tam, kde je řádek `r + b`
  vpravo od stromu prázdný; přeskočení prázdných řádků by mohlo ušetřit část práce (neměřeno).
- Čísla jsou ze zatíženého stroje; vedoucí agent benchmarky přeměří sekvenčně.

### Výsledek

Na našem vstupu `<answer>` čtverců (přijato na adventofcode.com 8. 12. 2026).

## Zjednodušení (8. 12. 2026)

Úklid kódu bez změny odpovědí (`tests/answers.rs`: 16/16). Criterion proti uložené baseline
z téhož dne (medián, µs, nic jiného neběželo).

- `count_squares` (bitset) používá `window()` místo vlastního posunu dvou slov; zrušen getter
  `height()`. `count_squares` 60,2 → 62,1 (+3 %, varianta jen pro srovnání, ne `part_one`);
  `part_one` 18,65 → 17,62 (šum mezi běhy).
- `count_rotated_masks`, tři pokusy měřené zvlášť:
  1. **přijato:** spočítat nejdřív okno řádku a při nule `continue` (žádný strom v úseku
     řádku → není co kontrolovat): 352,1 → 344,4 (−3 %);
  2. **zamítnuto:** pozice stromů posbírat jednou místo dvou průchodů `trees_in_row`:
     344,4 → 345,2 (bez zisku, navíc alokace);
  3. **přijato:** jedno nulové slovo navíc na konci každého sloupce a diagonály a okno
     `padded_window` jako jeden 128bitový posun (`u128` z dvou slov `>> start % 64`) bez
     `get().unwrap_or(0)` a bez větve: 344,4 → 300,0 (−13 %). Řádky okno bez paddingu
     (`window`) dál potřebují (bity za šířkou řádku odřízne maska).
  Celkem `part_two` 362,8 → 309,7 µs (−14,7 %).
