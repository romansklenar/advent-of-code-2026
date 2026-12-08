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

## Část 2

Odemkne se až po odeslání správné odpovědi na část 1.
