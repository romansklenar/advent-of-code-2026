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
   - Větší ID: `HashMap<u64, u32>`, výsledné dvojice se seřadí podle ID.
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

`cargo test --bin 01`:
- `test_part_one`: příklad ze zadání → `186276`;
- `test_part_one_sparse_ids`: velká ID (větev s `HashMap`) a shoda na třetím místě → vyhraje menší ID;
- `test_part_one_needs_three_ids`: méně než tři různá ID, písmeno, dvě čísla na řádku → `None`.

### Benchmark a profilování

- `cargo bench --bench day01` (criterion): `parse_ids` 12,6 µs, `part_one` 17,5 µs. Zhruba
  ¾ času zabere parsování, samotné počítání je levné.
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

## Část 2

Odemkne se až po odeslání správné odpovědi na část 1.
