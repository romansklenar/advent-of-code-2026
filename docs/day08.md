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

`cargo test --bin 08` (11 testů části 1; s částí 2 celkem 15, viz níže):
- `test_part_one`: příklad ze zadání, naivní i finální verze;
- `test_extend_steps_from_statement`: mezistavy po krocích 1–3 a celý 71písmenný řetězec po
  11 krocích, pro všechny tři stavitele řetězce;
- `test_letter_at_matches_example_string`: zpětné mapování pro každou pozici příkladu;
- `test_prealloc_is_exact`: `final_len` = skutečná konečná délka naivní verze a `Vec` nikdy
  nerealokuje (`capacity == len`);
- `test_all_windows_match_naive`: každé okno (start 1–90, délka 0–12) přes příklad a 16
  náhodných seedů délky 1–8 (sdílený generátor `advent_of_code::rng::XorShift`, projekt nemá `rand`); všechny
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
- `test_parse_rejects_missing_fields`: chybějící pole, start 0, prázdný seed, neznámý řádek;
- `test_parse_skips_blank_lines`: prázdné řádky (i jen s mezerami nebo `\r`) na začátku a na
  konci a `\r\n` nic nemění, v obou částech a obou verzích. Dřív `parse` vrátil na prázdném
  řádku `None` (chybí `:`), takže vstup s prázdným řádkem navíc neprošel. Prázdnost se
  kontroluje jen u řádku bez `:`, takže běžné řádky nic navíc nestojí: první verze
  s `filter(|l| !l.trim().is_empty())` zpomalila `parse` 90 → 108 ns, tahle ne (90 → 89 ns,
  `part_one` 402 → 402 ns, `part_two` 328 → 333 ns, v rámci šumu).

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
- ~~Sousední písmena hesla leží většinou ve stejném bloku a mapují se na sousední pozice
  pozpátku, takže by šlo mapovat celé úseky naráz místo písmeno po písmenu.~~ Vyřešeno v části 2:
  `password_runs` / `fill_runs` (viz „Algoritmus 3“ níže) mapuje celé úseky a je dnes finální
  verzí části 2. Část 1 zůstala u `password` po písmenech (16 písmen, rozdíl zanedbatelný).

### Výsledek

Na našem vstupu `<answer>` (přijato na adventofcode.com 8. 12. 2026).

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

### Po zjednodušení (8. 12. 2026)

Znovu všech osm benchmarků postupně, jeden po druhém, nic jiného neběželo (load average
≈ 2,8–3,6), tentokrát **po zjednodušení kódu** (viz „Zjednodušení“ na konci). Obě části, medián
criterionu; tabulka výše zůstává jako historie.

| Měření | Čas |
|---|---|
| `part_one_naive` / `prealloc` / `within` | 1,199 µs / 840 / 636 ns |
| `part_one` | **400 ns** |
| `part_two_naive` / po písmenech / `part_two` | 21,08 ms / 1,25 µs / **340 ns** |
| dlouhé heslo (10 000 písmen): po písmenech / úseky | 734 / 71,5 µs |

## Část 2

**Úloha:** stejný seed, stejný algoritmus prodlužování i délka hesla, jen začátek hesla se posune
o 10¹⁴ (sto bilionů) písmen dál. Příklad ze zadání: seed `abcde`, začátek 60 + 10¹⁴, 8 písmen →
`edebcaac`.

Naivní stavění řetězce tu nepřipadá v úvahu: řetězec by musel mít ~10¹⁴ bajtů, tj. **100 TB**,
a to i pro příklad. Zpětné mapování z části 1 (`letter_at`) ale s pozicí nemá problém: počet
skoků roste jen jako `log log p`. Část 2 je tedy hlavně o tom, jak výsledek **nezávisle ověřit**,
a o jedné optimalizaci, kterou v části 1 nemělo smysl dělat.

### Přetečení a typy

- Pozice 10¹⁴ + 1 238 se vejde do `u64` s obrovskou rezervou (`u64::MAX ≈ 1,8 · 10¹⁹`).
  `full_steps` stejně počítá `8q + 1` v `u128`, takže i tady je přesná.
- Posun se přičítá přes `checked_add` (`shifted_password`): `parse` přijme start až do
  `u64::MAX` a obyčejné `+` by v debug buildu zpanikařilo. Takový vstup vrátí `None` (test
  `test_part_two_edge_cases`).
- Návratový typ je `Option<String>` jako v části 1 (heslo jsou písmena, ne číslo).

### Algoritmus 1: jeden skok + postavený začátek (`part_two_naive`, `password_naive`)

Nejjednodušší věc, která ještě jde spočítat. Odvození:

1. Písmeno na pozici `p ≥ s` je kopií písmene na pozici `2k − j` (viz část 1), kde `k` je blok
   a `j` offset v něm.
2. Pro `p ≈ 10¹⁴` je `k ≈ √(2p) ≈ 1,41 · 10⁷`, takže `2k − j ≤ 2k ≈ 2,83 · 10⁷`.
3. Stačí tedy **jeden** skok zpět a pak číst z řetězce postaveného naivně (`extend_naive`) do
   délky ~2,8 · 10⁷ písmen, tj. ~28 MB. To se dá.
4. Blok `k` hledáme bez odmocniny: procházíme kroky jeden po druhém (`block_start += k + 1`), dokud
   pozice neleží v bloku. Pro další písmena hesla pokračujeme od nalezeného bloku.

**Složitost:** čas i paměť O(`√begin + length`): ~1,4 · 10⁷ iterací hledání bloku a ~2,8 · 10⁷
bajtů řetězce. Na skutečném vstupu ~29 ms (release). Je to „naivní“ referenční verze: jiná cesta
k bloku (lineární procházka místo `isqrt`) a písmena se čtou ze skutečně postaveného řetězce.

### Algoritmus 2: zpětné mapování po písmenech (`password` z části 1)

`shifted_password(input, OFFSET, password)`: totéž co `part_one`, jen se start posune. Cesty
(pozice od 0, `s = 8`):

| Pozice | Cesta | Skoků |
|---|---|---|
| 10¹⁴ + 1 238 (začátek našeho hesla) | → 26 533 220 → 13 326 → 209 → 27 → 6 | 5 |
| 10¹⁴ + 59 (začátek hesla v příkladu, `s = 5`) | → 26 534 396 → 12 147 → 258 → 44 → 13 → 4 | 6 |

Každé písmeno tedy stojí 5–6 skoků a v každém je `u128::isqrt`. Spočítáno skriptem (replika
algoritmu v Pythonu): pro našich 16 písmen je to **89 odmocnin**, pro 8 písmen příkladu 50.

**Složitost:** čas O(`length · log log begin`), paměť jen výsledných `length` bajtů.

### Algoritmus 3 (finální): mapování celých úseků (`part_two`, `password_runs`)

Tohle byla otevřená otázka z části 1. Pozorování: uvnitř jednoho bloku jdou sousední pozice na
sousední pozice **pozpátku** (offset `j` → `2k − j`, offset `j + 1` → `2k − j − 1`). Úsek hesla,
který leží v bloku `k` na offsetech `j … j + n − 1`, je tedy otočená kopie úseku
`2k − j − (n − 1) … 2k − j`. Funkce `fill_runs`:

1. Část okna, která leží v seedu, zkopíruje přímo.
2. Jinak spočítá `k` a `j` pro první pozici (jedna `isqrt`), vezme `n` = kolik písmen okna ještě
   zbývá do konce bloku (`k − j + 1`, nejvýš zbytek okna).
3. Ten úsek naplní **rekurzivně** z cílového úseku a pak ho otočí na místě (`reverse`).
4. Pokračuje zbytkem okna (další blok).

Na úrovni 10¹⁴ mají bloky ~1,4 · 10⁷ písmen (z našeho začátku zbývá do konce bloku
12 391 086 písmen), takže 16písmenné okno se celé vejde do jednoho bloku a místo 16 odmocnin se
počítá jedna. Okno se dělí, až když narazí na hranici bloku. Spočítáno replikou `fill_runs`
v Pythonu pro náš začátek: na úrovních 10¹⁴, ~2,7 · 10⁷ a ~13 000 zůstává okno celé (1 odmocnina
na úroveň), rozpadne se až na úrovni ~200 (kusy 4 + 12 písmen) a níž; celkem **15 odmocnin**
místo 89. Pro příklad také 15 místo 50. Rekurze má hloubku jako počet skoků (~5–6); na každé úrovni
se okno délky `L` rozpadne nejvýš na `⌈L / délka bloku⌉ + 1` kusů.

**Složitost:** O(`počet úseků · log log begin + length`), pro krátké heslo prakticky
O(`log log begin + length`); paměť jen výsledných `length` bajtů (rekurze pracuje přímo
v podřezech výsledku, nic dalšího nealokuje).

### Optimalizace a proč

Časy z criterionu, jedna sada `cargo bench --bench day08 -- day08_part2`. **Pozor:** stroj byl
silně vytížený (load average ≈ 22, sedm dalších agentů souběžně kompilovalo a měřilo), absolutní
čísla jsou proto zašuměná; porovnávat má smysl jen verze v tomtéž běhu. Lead to později přeměří
postupně.

| Verze | `day08_part2` (16 písmen od 10¹⁴ + 1 239) | `day08_part2_long` (10 000 písmen) | DHAT | Co se změnilo |
|---|---|---|---|---|
| `part_two_naive` | 28,7 ms | – | neměřeno (odhad níže) | 1 skok + 28 MB řetězce |
| `part_two_per_letter` (`password`) | 1,51 µs | 1,01 ms | – | zpětné mapování po písmenech |
| **`part_two`** (`password_runs`) | **437 ns** | **117 µs** | **16 B / 1 alokace** | mapování celých úseků |

První (zahozená) sada měření, rovněž pod zátěží: 1,55 µs → 518 ns a 1,02 ms → 132 µs; poměry
sedí. `cargo solve 8 --release` (jedno studené spuštění): část 2 1,7 µs (s `password` 2,5 µs).
`cargo time 8`: část 2 400 ns (průměr přes ~2 mil. opakování), část 1 501 ns.

Proč a co jsme se naučili:
- **Zpětné mapování po písmenech je ~19 000× rychlejší než naivní verze** (28,7 ms → 1,51 µs)
  a nepotřebuje 28 MB paměti. Naivní verze utratí čas hlavně stavěním 28 MB řetězce po bajtech
  a lineárním hledáním bloku (1,4 · 10⁷ iterací); to je **hypotéza** z počtu operací,
  neprofilovali jsme, která z těch dvou částí převažuje.
- Proti části 1 (0,42 µs) je `part_two_per_letter` ~3,5× pomalejší: 5 skoků místo 3–4 a odmocnina
  z větších čísel. Že `u128::isqrt` je pro větší čísla dražší, je **hypotéza**
  (`day08_letter_at` v části 1 to naznačuje: 16 ns na pozici 1 238, 87 ns na 10¹⁸).
- **Mapování úseků je ~3,5× rychlejší na 16 písmenech** (1,51 µs → 437 ns) a ~8,7× na 10 000
  písmenech (1,01 ms → 117 µs). Místo 89 odmocnin (16 písmen × 5–6 skoků) jich je 15: jedna
  na každý úsek na každé úrovni (spočítáno, viz výše). Že právě úspora odmocnin vysvětluje
  zrychlení, je **hypotéza** (sedí řádově, neprofilovali jsme). Přibyla jen `reverse` krátkých úseků, která je levná. Na
  10 000 písmenech vychází ~12 ns na písmeno; zbytek času jsou **pravděpodobně** (neměřeno)
  nízké úrovně, kde jsou bloky krátké a okno se rozpadá na mnoho kusů.
- Část 1 jsme na `password_runs` nepřepínali: zadání bylo neměnit její chování, a s 3–4 skoky by
  zisk byl menší (neměřeno).

### Zamítnuté pokusy

- **Postavit celý řetězec** (`part_one_naive` s posunutým startem): 10¹⁴ bajtů ≈ 100 TB, nejde
  ani pro příklad. Proto `part_two_naive` dělá jeden skok.
- **`u64::isqrt` místo `u128`** (pro `q < 2⁶⁰`, zde `q ≈ 10¹⁴`): v části 1 vyšla nejednoznačně
  a po přechodu na mapování úseků se počítá jen 15 odmocnin, takže by ušetřila nanejvýš desítky
  ns (odhad). Neměřili jsme ji znovu (otevřená otázka).

### Nezávislé ověření výsledku

1. `part_two_naive` == `part_two` == `password` na skutečném vstupu (benchmark to před měřením
   ověřuje `assert_eq!`) a na příkladu, kde zadání odpověď přímo uvádí (`edebcaac`, test
   `test_part_two`). Příklad je jediná kontrola z primárního zdroje, která by chytila záměnu
   indexování od 0 a od 1 v tomto měřítku.
2. Krátký skript v Pythonu (mimo repozitář, `python3 -I`, celá čísla s libovolnou přesností):
   řetězec staví simulací přes řezy `bytearray`, blok hledá **binárním vyhledáváním** přes
   `T(k)` (žádná odmocnina) a kontroluje `T(k) ≤ q < T(k + 1)`, pak udělá jeden skok a čte
   z postaveného řetězce. Sám sebe ověří na příkladu (část 1 `dceacbed`, část 2 `edebcaac`) a na
   našem vstupu dá pro část 1 přijatou odpověď a pro část 2 totéž co Rust.

### Testy

`cargo test --bin 08` má teď **16 testů** (11 z části 1 + 4 nové, `test_part_two` je přepsaný,
a `test_parse_skips_blank_lines` z code review):
- `test_part_two`: příklad ze zadání (`edebcaac`) pro všechny tři verze;
- `test_offset_zero_is_part_one`: s posunem 0 dají všechny tři čtecí funkce výsledek části 1;
- `test_readers_match_built_string`: všechny tři čtecí funkce proti naivně postavenému řetězci
  (20 000 písmen) pro 9 seedů, začátky 0–399 (i uvnitř seedu) a kolem 19 000, délky 0–300, takže
  okna přecházejí přes hranice bloků i přes konec seedu;
- `test_readers_agree_far_away`: pozice 10¹², okno přes hranici bloku těsně u 10¹² a 10¹⁴ + 1 238
  pro 7 náhodných seedů; tam se řetězec postavit nedá, ale `password_naive` staví jen ~√pozice;
- `test_part_two_edge_cases`: seed délky 1 (`None` pro 10¹⁴, `xx`, `None` pro 3 písmena), start
  u `u64::MAX` (posun přeteče → `None`, žádná panika), prázdné okno.

### Benchmark a profilování

- `cargo bench --bench day08`: nové skupiny `day08_part2` (naivní / po písmenech / úseky na
  skutečném vstupu; naivní má `sample_size(10)`, protože jedna iterace trvá desítky ms)
  a `day08_part2_long` (10 000 písmen od 10¹⁴ + 1 238). Před měřením se ověří, že verze dávají
  stejný výsledek.
- `cargo solve 8 --dhat` → `dhat-heap-08-part2.json`: **16 B v 1 alokaci**, špička i konec
  16 B. Je to jen výsledné heslo: `vec![0; length]` v `password_runs`, které `String::from_utf8`
  převezme bez kopírování. Rekurze nic nealokuje.
- Naivní verzi DHATem neměříme (`cargo solve --dhat` profiluje jen `part_two`). **Odhad**
  (nespočítáno nástrojem): `Vec` cílů 16 × 8 = 128 B a řetězec ~2,8 · 10⁷ B, který při
  zdvojování kapacity skončí na 2²⁵ B ≈ 33,5 MB; celkem alokováno ~67 MB.

### Otevřené otázky

- Zrychlila by `u64::isqrt` (nebo odhad `k` z předchozí úrovně) ještě `password_runs`? Odmocnin
  je teď 15, takže zisk by byl malý.
- Na dlouhých heslech (10 000 písmen) je ~12 ns na písmeno. Kde přesně ten čas je (nízké úrovně
  s krátkými bloky?) jsme neprofilovali.

### Výsledek

Na našem vstupu `<answer>` (přijato na adventofcode.com 8. 12. 2026).

## Zjednodušení (8. 12. 2026)

Úklid kódu bez změny odpovědí (`tests/answers.rs`: 16/16). Criterion proti uložené baseline
z téhož dne (medián, µs, nic jiného neběželo).

- `extend_naive` a `extend_prealloc` sdílí smyčku `extend_from`; `part_one_naive` je
  `part_one_with(input, extend_naive)`; `block(q) -> (k, j)` sdílí `letter_at` a `fill_runs`.
  Testy berou `rng.below(26)`.
- Střídavě měřeno (staré / nové, ns): `part_one` 402 / 403 / 400 / 402, `part_two`
  345 / 340 / 335 / 340: v šumu.
