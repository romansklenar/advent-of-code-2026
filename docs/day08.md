# Den 8: Word Pass

Řešení: [`src/bin/08.rs`](../src/bin/08.rs) · benchmark: [`benches/day08.rs`](../benches/day08.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

## Část 1

**Úloha:** máme krátký řetězec písmen (*seed*) a dvě čísla: začátek a délku hesla. Řetězec se
prodlužuje po krocích: v kroku `n` (od 1) vezmeme `n` písmen počínaje `n`-tým písmenem, otočíme
je pozpátku a připojíme na konec. Řetězec prodlužujeme, dokud neobsahuje celé heslo, a pak z něj
heslo přečteme (začátek se počítá od 1). Příklad ze zadání: seed `abcde`, po 11 krocích má
řetězec 71 písmen a heslo od 60. písmene o délce 8 je `dceacbed`.

Náš vstup: seed má 8 písmen, heslo začíná na 1 239. písmenu a má 16 písmen. Řetězec tedy musí
mít aspoň 1 254 písmen, což je 50 kroků a 1 283 písmen.

### Délka po `k` krocích

Krok `n` připojí `n` písmen, takže po `k` krocích má řetězec
`s + T(k)` písmen, kde `s` je délka seedu a `T(k) = 1 + 2 + … + k = k(k + 1)/2`
(trojúhelníkové číslo). Délka roste kvadraticky: na milion písmen stačí ~1 414 kroků.

Pozor na seed délky 1: krok 1 z `x` udělá `xx`, ale krok 2 potřebuje 3 písmena (od 2. písmene
dvě) a řetězec má jen 2. Takový řetězec se už neprodlouží a obě verze vrátí `None`. Pro `s ≥ 2`
krok `n` potřebuje písmena až do indexu `2n − 2` a ta už vždy existují
(`2n − 1 ≤ s + T(n − 1)` platí pro všechna `n`, když `s ≥ 2`; ověřují to i testy).

### Algoritmus 1: postavit řetězec (`part_one_naive` a varianty)

Přímo podle zadání: `Vec<u8>` se seedem, v každém kroku se připojí `n` písmen pozpátku, dokud
není dost dlouhý, pak se vyřízne okno.

**Složitost:** čas i paměť O(`start + length`), tedy úměrné délce celého řetězce až po konec hesla.

### Algoritmus 2 (finální): zpětné mapování pozice do seedu (`letter_at`)

Řetězec vůbec nestavíme. Každé písmeno hesla je kopií nějakého dřívějšího písmena, a to zase kopií
dřívějšího, až se dostaneme do seedu. Stačí tedy umět spočítat, *odkud* písmeno na dané pozici
pochází.

Odvození krok za krokem (pozice počítáme **od 0**):

1. Seed zabírá pozice `0 … s − 1`.
2. Před krokem `n` má řetězec `s + T(n − 1)` písmen, takže blok kroku `n` zabírá pozice
   `s + T(n − 1) … s + T(n) − 1` (je to `n` pozic).
3. Krok `n` kopíruje `n` písmen „od `n`-tého písmene“, tj. (od 0) pozice `n − 1 … 2n − 2`, a
   to pozpátku. Písmeno s offsetem `j` v bloku (`j = 0 … n − 1`) je tedy písmeno z pozice
   `(n − 1) + (n − 1 − j) = 2(n − 1) − j`.
4. Pro pozici `p ≥ s` označme `q = p − s` (kolikáté připojené písmeno to je) a `k = n − 1`.
   Hledáme blok, tedy `k` takové, že `T(k) ≤ q < T(k + 1)`, neboli **největší `k` s
   `T(k) ≤ q`**. Pak `j = q − T(k)` a nová pozice je `p' = 2k − j`.
5. Opakujeme, dokud `p' ≥ s`. Pak je výsledkem `seed[p']`.

Kontrola na příkladu (`s = 5`): `p = 6` → `q = 1`, `k = 1` (`T(1) = 1 ≤ 1 < 3`), `j = 0`,
`p' = 2` → `c`. Řetězec `abcdea`**`c`**`b…` to potvrzuje. Test
`test_letter_at_matches_example_string` takto ověří všech 71 pozic příkladu.

**Jak najít `k` bez smyčky (`full_steps`):** `T(k) ≤ q ⇔ k² + k ≤ 2q ⇔ (2k + 1)² ≤ 8q + 1`.
Největší takové `k` je tedy `k = (⌊√(8q + 1)⌋ − 1) / 2`, kde `⌊√x⌋` je celočíselná odmocnina
(`u128::isqrt` ze standardní knihovny). Je přesná, žádné zaokrouhlování jako u `f64`.
`8q + 1` se pro `q` blízko `u64::MAX` nevejde do `u64`, proto počítáme v `u128`. Test
`test_full_steps_near_u64_max` ověřuje hranice bloků na začátku i úplně nahoře u `u64::MAX`.

**Kolik skoků to stojí:** `p ≈ s + k²/2` a `p' ≤ 2k`, takže `p' ≲ 2√(2p)`. Každý skok
pozici zhruba *odmocní*, a počet skoků proto roste jako `log log p`. Spočítané cesty pro náš
seed (`s = 8`):

| Pozice (od 0) | Cesta | Skoků |
|---|---|---|
| 1 238 (začátek hesla) | 1 238 → 93 → 17 → 3 | 3 |
| 999 999 | 999 999 → 1 826 → 70 → 13 → 2 | 4 |
| 10¹⁸ | 10¹⁸ → 1 593 684 271 → 96 845 → 621 → 50 → 10 → 1 | 6 |
| `u64::MAX` ≈ 1,8 · 10¹⁹ | … → 9 401 949 891 → 162 870 → 1 013 → 73 → 10 → 1 | 6 |

Pro všech 16 písmen našeho hesla jsou to 3–4 skoky.

**Složitost:** čas O(`length · log log start`), paměť O(1) navíc (jen výsledných `length`
bajtů). Funguje i pro `start` kolem 10¹⁸, kde by naivní verze potřebovala exabajty paměti
(test `test_huge_start`).

### Optimalizace a proč

Časy z criterionu na skutečném vstupu, všechny verze v **jednom** běhu `cargo bench --bench day08`.
Stroj byl při měření vytížený paralelními buildy (4 další agenti), absolutní čísla jsou proto
zašuměná; porovnávat má smysl jen verze mezi sebou. Skupina `day08_far` je stejný seed, ale
heslo začíná na milióntém písmenu (řetězec 1 000 413 písmen), aby bylo vidět, jak verze škálují.

| Verze | `day08` (start 1 239) | `day08_far` (start 10⁶) | DHAT (start 1 239) | Co se změnilo |
|---|---|---|---|---|
| `part_one_naive` | 1,21 µs | 580 µs | 4 104 B / 10 alokací | `push` po bajtech, `Vec` roste zdvojováním |
| `part_one_with(extend_prealloc)` | 0,85 µs | 504 µs | – | přesná kapacita předem (`final_len`) |
| `part_one_with(extend_within)` | 0,71 µs | 54 µs | – | + `extend_from_within` a `reverse` celého bloku |
| **`part_one`** (zpětné mapování) | **0,42 µs** | **0,66 µs** | **16 B / 1 alokace** | řetězec se nestaví vůbec |

Z toho samotné `parse` stojí ~0,1 µs. Jedno studené spuštění `cargo solve 8 --release`:
5,0 µs před, 2,3 µs po; `cargo time 8`: 629 ns (průměr přes 1,5 mil. opakování).

Proč a co jsme se naučili:
- **Předalokace pomohla málo** (1,21 → 0,85 µs; na milionu písmen 580 → 504 µs, což je v
  šumu). `Vec` při růstu zdvojuje kapacitu, takže realokací je jen log₂(n) (zde 8) a kopírovaných
  bajtů celkem < 2n. Hlavní náklad je tedy jinde. **Hypotéza** (neprofilováno, strojový kód
  jsme nečetli): je to `push` po jednom bajtu, kde každý `push` kontroluje kapacitu a `text[i]`
  meze. Podporuje to další řádek tabulky: když se `push` nahradí kopírováním celého bloku,
  zrychlení je 10×.
- **`extend_from_within` + `reverse` pomohly 10× na velkém vstupu** (504 → 54 µs). Místo `n`
  jednotlivých `push` je to jedno `memcpy` bloku a otočení na místě, obojí v těsné smyčce bez
  kontrol, kterou kompilátor umí zpracovat po větších kusech. Na malém vstupu (bloky ≤ 50 B) je
  zisk menší. Že `reverse` kompilátor vektorizuje, je **hypotéza**, strojový kód jsme nekontrolovali.
- **Zpětné mapování** je jiný algoritmus a vyhrává všude: na skutečném vstupu ~3× proti naivní
  verzi, na startu 10⁶ ~900× (580 µs → 0,66 µs), a čas skoro neroste se `start`. Jedno písmeno
  stojí ~16 ns (pozice 1 238), ~31 ns (10⁶), ~87 ns (10¹⁸); skupina `day08_letter_at`.
  Lepší algoritmus porazí mikrooptimalizaci stavění řetězce.
- **Výsledný `Vec` s přesnou kapacitou:** první verze `password` byla
  `(begin..end).map(…).collect::<Option<Vec<u8>>>()`. DHAT ukázal 24 B ve 2 alokacích:
  `collect` přes `Option` nezná délku předem (dolní odhad velikosti je 0), začne s 8 B a pak
  zdvojí na 16 B. `Vec::with_capacity(length)` + smyčka s `?` → 16 B v 1 alokaci. Na čase se to
  měřitelně neprojevilo (421 vs. 424 ns, v šumu).

### Zamítnuté pokusy

- **Rychlá cesta přes `u64::isqrt`** (pro `q < 2⁶⁰`, jinak `u128`): `letter_at` zrychlila o ~15 %,
  ale celé `part_one` vyšlo v tomtéž běhu o ~12 % *pomaleji*. Výsledek nejednoznačný a pod
  zátěží, větev navíc kód komplikuje, tak jsme zůstali u `u128`. (Možná stojí za přeměření
  na klidném stroji.)
- **Odmocnina přes `f64` a oprava ±1** (`sqrt` je jedna instrukce procesoru, pak smyčky, které
  `k` dorovnají přesně podle `T(k)` v `u128`): pomalejší, `part_one` 674 ns místo 421 ns,
  `letter_at` na pozici 1 238 26 ns místo 16 ns (jen na 10¹⁸ vyšla srovnatelně, 78 vs. 87 ns).
  Opravné porovnání `T(k)` v `u128` stojí víc, než ušetří hardwarová odmocnina. Navíc `f64` má
  jen 53 bitů mantisy, takže bez opravy by pro velká `q` dávala špatné `k`.

### Testy

`cargo test --bin 08` (11 testů):
- `test_part_one`: příklad ze zadání, naivní i finální verze;
- `test_extend_steps_from_statement`: mezistavy po krocích 1–3 a celý 71písmenný řetězec po
  11 krocích, pro všechny tři stavitele řetězce;
- `test_letter_at_matches_example_string`: zpětné mapování pro každou pozici příkladu;
- `test_prealloc_is_exact`: `final_len` = skutečná konečná délka naivní verze a `Vec` nikdy
  nerealokuje (`capacity == len`);
- `test_all_windows_match_naive`: každé okno (start 1–90, délka 0–12) přes příklad a 16
  náhodných seedů délky 1–8 (vlastní mini generátor xorshift, projekt nemá `rand`); všechny
  čtyři verze musí dát totéž, včetně `None`;
- `test_letter_at_matches_naive_on_long_strings`: 200 000 písmen pro 9 náhodných seedů,
  písmeno po písmenu proti postavenému řetězci;
- `test_edge_cases`: start 1, okno uvnitř seedu, prázdné okno, seed délky 1 (`xx`, pak `None`),
  seed délky 2;
- `test_full_steps_near_u64_max`: `full_steps` přesně na hranicích bloků, i u `u64::MAX`;
- `test_huge_start`: hesla od pozice 10¹⁸ a od `u64::MAX − 16` (okno končí přesně na konci
  `u64`) a přetečení konce okna → `None`. Naivní verzi tu jako kontrolu použít nejde, proto test
  má vlastní nezávislou „věštbu“: krok hledá **binárním vyhledáváním** přes přesná `T(k)` (ne
  přes `isqrt` jako `full_steps`), skáče zpět jen dokud je pozice ≥ 200 000 (stačí 2 skoky) a
  písmeno čte z naivně postaveného začátku řetězce. Seed je v testu vymyšlený (`abcdefgh`),
  skutečný vstup do kódu nepatří;
- `test_parse_rejects_missing_fields`: chybějící pole, start 0, prázdný seed.

### Benchmark a profilování

- `cargo bench --bench day08`: skupiny `day08` (skutečný vstup), `day08_far` (start 10⁶) a
  `day08_letter_at` (jedno písmeno na pozicích 1 238, 10⁶, 10¹⁸). Před měřením ověří, že všechny
  verze dávají stejný výsledek.
- `cargo solve 8 --dhat` (report `dhat-heap-08-part1.json`):
  - **před** (naivní): 4 104 B v 10 alokacích, špička 2 064 B ve 2 blocích. Rozpad: `Vec` roste
    8 → 16 → 32 → … → 2 048 B (kapacity 8 + 16 + … + 2 048 = 4 088 B v 9 alokacích; potřeba
    byla 1 283 B) + 16 B výsledný `String`. Špička 2 064 B = buffer 2 048 B + 16 B kopie hesla
    (`to_vec`), dokud ještě žije celý řetězec. Že se při realokaci starý a nový buffer
    nesčítají (DHAT ji bere jako jednu operaci), je **odvozeno z čísel**, ne z dokumentace DHAT;
    s 4 104 B / 10 bloky / špičkou 2 064 B to ale sedí přesně.
  - **po** (zpětné mapování): 16 B v 1 alokaci, to je jen samotné heslo
    (`String::from_utf8` převezme buffer `Vec` bez kopírování).
  - Varianty `extend_prealloc`/`extend_within` jsme DHATem neměřili; očekávání (nespočítáno
    nástrojem, jen odhad) je 1 283 + 16 B ve 2 alokacích.

### Otevřené otázky

- Zrychlila by se `full_steps` jiným výpočtem odmocniny (např. `u64::isqrt` nebo odhad z
  předchozího skoku)? Měření pod zátěží bylo nejednoznačné, viz zamítnuté pokusy.
- Sousední písmena hesla leží většinou ve stejném bloku a mapují se na sousední pozice
  pozpátku, takže by šlo mapovat celé úseky naráz místo písmeno po písmenu. Při 16 písmenech
  a ~16 ns na písmeno to nemá smysl; pro dlouhá hesla možná ano (neověřeno).

### Výsledek

Na našem vstupu `<answer>` (zatím neodesláno).

## Sekvenční přeměření

Tabulky výše vznikly pod zátěží (pět agentů měřilo souběžně). 8. 12. 2026 jsme všechny
benchmarky (`cargo bench --bench dayNN`, dny 1–8) spustili znovu postupně, jeden po druhém
(load average ≈ 2,5–4,5). Medián criterionu:

| Měření | Čas |
|---|---|
| `part_one_naive` | 1,17 µs |
| `part_one_prealloc` / `part_one_within` | 794 / 636 ns |
| `part_one` (zpětné mapování) | **402 ns** |
| start 10⁶: naivní / within / zpětné mapování | 490 µs / 52,5 µs / 657 ns |
| `letter_at` na pozici 1238 / 10⁶ / 10¹⁸ | 15,6 / 29,5 / 81,9 ns |

Závěry z tabulek výše platí; absolutní čísla se liší jen v jednotkách procent.

## Část 2

Odemkne se až po odeslání správné odpovědi na část 1.
