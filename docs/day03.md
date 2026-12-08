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

Na našem vstupu `<answer>` čtverců (zatím neodesláno).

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

## Část 2

Odemkne se až po odeslání správné odpovědi na část 1.
