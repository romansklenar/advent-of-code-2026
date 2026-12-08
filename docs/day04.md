# Den 4: Perilous Pier

Řešení: [`src/bin/04.rs`](../src/bin/04.rs) · benchmark: [`benches/day04.rs`](../benches/day04.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

## Část 1

**Úloha:** každý řádek je čárový kód složený z barev `r o y g b v` a nečitelných míst `?`.
Tiskárna dostane krátký seznam barev a opakuje ho dokola, dokud nemá kód potřebné délky.
Hledáme nejkratší takový seznam: nejmenší **periodu** `p`, při které se kód dá vytisknout. Místo
s `?` může mít libovolnou barvu. Výsledek je součet period přes všechny řádky.
Příklady ze zadání: `rgbrgbrgbr` → 3, `?rv` → 2, `???` → 1, součet všech šesti příkladů je `16`.

Náš vstup: 4 038 řádků dlouhých 2 až 8 znaků (každá délka zhruba stejně často), 24 038 bajtů.
Většina znaků je `?`: 2 086 řádků (52 %) má nejvýš jednu známou barvu, a ty mají periodu 1.

### Formulace

Perioda `p` funguje, právě když v každé zbytkové třídě `i mod p` (pozice `i, i+p, i+2p, …`) je
nejvýš jedna známá barva. Dvě pozice jsou ve stejné třídě, právě když je jejich vzdálenost
**násobkem** `p`. Proto:

- **Špatný posun** `k`: existují pozice `i` a `i + k` se dvěma *různými* známými barvami.
- `p` funguje, právě když žádný násobek `p` (`p, 2p, 3p, …` menší než délka) není špatný posun.
- `p = délka` funguje vždy (nemá žádný násobek uvnitř kódu), takže odpověď je nejvýš délka.

Pozor na past: nestačí kontrolovat jen posun `p`. U `r?g` je posun 1 v pořádku (vedle každé barvy
je `?`), ale posun 2 ne (`r` vs. `g`). Perioda 1 tedy neplatí, protože 2 je násobek 1. Odpověď je 3.
Hlídá to test `test_min_period_examples`.

### Algoritmus (finální)

1. **Jeden průchod po bajtech** (`part_one`). Tabulka `CODE: [u8; 256]` (spočítaná při
   kompilaci) zařadí každý bajt jedním čtením: barva → kód 1–6, `?` → 0, `\n` → konec kódu,
   `\r` → přeskočit, cokoli jiného → `None`. Žádné `lines()`, `trim` ani samostatná kontrola znaků.
2. **Bitové roviny** (`Planes`): kód barvy má 3 bity, takže kód o ≤ 64 pozicích uložíme do čtyř
   čísel `u64`: `known` (bit `i` = na pozici `i` je barva) a tři roviny `planes[0..3]` (bit `i`
   roviny `b` = bit `b` kódu barvy na pozici `i`). Přidání pozice je bez větvení (`push`).
3. **Špatné posuny naráz** (`bad_shifts`): pro posun `k` porovnáme *všechny* pozice najednou:
   `known & (known >> k)` = obě pozice známé, `(a ^ a >> k) | (b ^ b >> k) | (c ^ c >> k)` =
   barvy se liší. Je-li průnik nenulový, posun `k` je špatný. Výsledkem je maska `bad`.
4. **Nejmenší perioda z masky:** má-li kód nejvýš jednu známou barvu (`known & (known − 1) == 0`,
   tedy nejvýš jeden nastavený bit), je odpověď 1 a posuny se vůbec nepočítají. Jinak pro kódy
   do 8 pozic má `bad` jen bity 1–7, tedy 256 možností, a tabulka `MIN_PERIOD[bad]` (spočítaná
   při kompilaci) dává odpověď jedním čtením. Jinak hledáme první `p` s `bad & MULTIPLES[p] == 0`,
   kde `MULTIPLES[p]` je maska násobků `p`.
5. Kódy delší než 64 pozic (v našem vstupu nejsou) spadnou na naivní `min_period_naive`.

**Proč spočítat všechny posuny předem:** každý posun se spočítá jednou a pak se jen čte z masky,
i když ho potřebuje víc kandidátů `p` (posun 6 je násobkem 1, 2, 3 i 6). Ověřit, že platí `p = 1`,
vyžaduje *všechny* posuny. Líné vyhodnocování by ušetřilo jen u kódů, kde `p = 1` brzy selže, a
přidalo by větve; při nejvýš 7 posunech po několika instrukcích jsme ho nezkoušeli.

**Složitost:** naivní verze O(L²) na řádek (pro každé `p` projde celý kód). Finální O(L) na
sestavení rovin + O(L) posunů po O(1) operacích (pro L ≤ 64), tedy O(L) na řádek a O(n) celkem.
Paměť: O(1), žádná alokace na haldě (alokuje jen fallback pro kódy delší než 64).

### Optimalizace a proč

> **Měřeno pod zátěží:** paralelně běželi další čtyři agenti (load average 3–14). Absolutní čísla
> proto kolísají; srovnávat má smysl jen verze ze *stejného* běhu criterionu. Na začátku (krátké
> měření) vyšel stejný kód (`part_one` jako tenký obal nad `part_one_lines`) jednou 63 a jednou
> 72 µs. Pak jsme měřili s `--measurement-time 4` a vždy dvakrát po sobě: běhy se shodovaly
> do ~2 % a obal i originál vyšly shodně 55,7 µs. Pro jistotu je dobré vše přeměřit za sebou
> na nevytíženém stroji.
>
> **Různé buildy nejsou srovnatelné:** stejná funkce měla v různých buildech opakovatelně jiný
> čas, např. `min_period_naive` ~69 µs v pokusném buildu a ~49 µs ve finálním, a to v každém
> běhu. Příčinu neznáme. Hypotéza: jiné rozmístění kódu v paměti, nebo jiná rozhodnutí
> kompilátoru o inlinování, když je v souboru víc funkcí. Ověřené to není. Srovnávat proto
> jen čísla ze stejného buildu.

**Pokusný build** (všechny varianty vedle sebe v jednom souboru, jeden běh criterionu, medián v µs,
skutečný vstup; v repozitáři zůstala jen naivní a finální verze):

| Krok | Celé `part_one` | Co se změnilo |
|---|---|---|
| 1. naivní (`part_one_naive`) | 111,0 | `lines()` + `trim` + kontrola znaků + `step_by` pro každé `p` (původní verze; od code review dělí podle `\n` a `\r` zahodí, viz Testy) |
| 2. rychlé dělení řádků | 75,6 | `split(b'\n')` po bajtech + kontrola tabulkou `CODE`, perioda stále naivně |
| 3. + bitové roviny | 69,3 | parse do rovin, `bad_shifts`, `find` přes `MULTIPLES` |
| 4. + předčasný konec + tabulka | 66,9 | ≤ 1 známá barva → 1; `MIN_PERIOD[bad]` místo `find` |
| 5. jeden průchod po bajtech | 50,3 | žádné dělení na řádky, roviny se staví průběžně; `match` na `\n`/`\r`/ostatní |
| 6. jedna tabulka na všechny bajty (**= finální algoritmus**) | 43,8 | `\n` a `\r` mají v `CODE` vlastní hodnoty → častý případ = jedno porovnání `code <= MAX_COLOUR` |
| 7. pevných 7 posunů místo předčasného konce | 40,7 | vypadalo jako zlepšení, ve stejném buildu se ukázalo jako zhoršení (viz níže) → zamítnuto |

**Finální build** (dva běhy po sobě, medián v µs):

| Funkce | Běh 1 | Běh 2 |
|---|---|---|
| `part_one_naive` | 110,3 | 110,3 |
| **`part_one`** | **43,9** | **43,8** |
| `min_period_naive` (všech 4 038 kódů, předem rozdělené) | 48,8 | 48,7 |
| `Planes::parse` (všech 4 038 kódů) | 23,0 | 22,9 |
| `Planes::min_period` (všech 4 038 kódů) | 14,4 | 14,4 |

Celkem **≈ 2,5× rychleji** než naivní verze. `cargo time 4` (22 000 opakování): 44,0 µs.

**A/B test kroku 7 ve stejném buildu** (dva běhy po sobě, výsledky se shodovaly do 0,3 µs):

| Varianta | Celé řešení | `min_period` izolovaně |
|---|---|---|
| předčasný konec + tabulka, přes pomocnou funkci `period` (**finální**) | 43,9 | 14,5 |
| pevných 7 posunů + tabulka, výpočet přímo ve smyčce | 45,6 | 16,7 |
| pevných 7 posunů + tabulka, přes `period` | 46,0–46,1 | 16,5 |
| předčasný konec + tabulka, výpočet přímo ve smyčce (jiný build) | 38,6 | 14,5 |

Krok 7 je tedy o ~2 µs (~4 %) *horší*, a to v celku i izolovaně. Zdánlivé zlepšení 43,8 → 40,7
v pokusném buildu bylo srovnání napříč verzemi s jinou strukturou kódu. Poslední řádek (38,6) je
z jiného buildu: když jsme stejnou úpravu (výpočet přímo ve smyčce místo `period`) zkusili ve
finálním souboru, vyšlo 43,8, tedy žádný rozdíl. Zrychlení na 38,6 jsme tedy nedokázali zopakovat
a ve finální verzi zůstala jednodušší pomocná funkce `period`.

Proč a co jsme se naučili:
- **Největší díl času byl v parsování, ne v hledání periody.** Naivní `min_period_naive` samotné
  stojí ~49 µs (ve finálním buildu), celé naivní řešení ~110 µs. Zbytek (~60 µs) byl `lines()`,
  `trim`, filtr prázdných řádků a kontrola znaků `b"roygbv?".contains(&c)` (pro každý znak
  průchod sedmi bajty). Krok 2 (jen lepší dělení a kontrola tabulkou) ušetřil ~35 µs.
- **Bitové roviny:** parse 23 µs + perioda 14,4 µs ≈ 37 µs vs. 49 µs naivně (izolovaně, finální
  build). Zrychlení periody je velké (3,4×), ale kódy jsou krátké (2–8 znaků), takže sestavení
  rovin stojí víc než samotný výpočet.
- **Past v benchmarku:** první verze benchmarku `planes_parse` ukazovala 12 µs. Výsledek
  `parse` se ale nikde nepoužil (jen `count()` hodnot `Some`), takže kompilátor mohl zápisy do
  rovin vynechat a změřit jen kontrolu znaků. Po obalení výsledku do `black_box` je to 23 µs.
  Poučení: co benchmark nepoužije, to kompilátor smí zahodit.
- **Jeden průchod po bajtech (krok 5)** odstranil dělení na řádky i dvojí čtení bajtů: −17 µs.
  V krocích 3–4 (s `split`) zabíralo dělení na řádky a režie na řádek zhruba 30–40 µs; přesně to
  rozdělené nemáme. Hypotéza: špatně předvídané větve na konci každého řádku (délky 2–8 jsou
  náhodné), neověřeno.
- **Jedna tabulka pro všechny bajty (krok 6):** místo `match` se třemi větvemi je nejčastější
  případ (barva nebo `?`, 5 z 6 bajtů) jedno porovnání. −6,5 µs.
- **Předčasný konec pro ≤ 1 známou barvu:** polovina řádků (52 %) má periodu 1, takže se jim
  ušetří celý výpočet posunů. Izolovaně: samotné `find` 28,4 µs, s předčasným koncem 23,2,
  s tabulkou 21,4, s obojím 14,5 (pokusný build).
- **Tabulky jsou `const`** (`CODE`, `MULTIPLES`, `MIN_PERIOD`): spočítá je kompilátor, za běhu
  nestojí nic. V `const` bloku musí být smyčky `while` (jako v [`docs/day02.md`](day02.md)).

#### Zamítnuté pokusy

| Pokus | Čas | Proč zamítnuto |
|---|---|---|
| pevných 7 posunů pro délku ≤ 8 (bez větve „≤ 1 barva“) | 46,0 vs. 43,9 (stejný build) | o ~4 % pomalejší, viz A/B test výše |
| bez `step_by`: pole slotů indexované `j`, které se nuluje při `j == p` (`min_period_slots`) | 66,2 izolovaně vs. 69,2; s dělením řádků 93,4 vs. 75,6 | v izolaci o 4 % rychlejší (na hranici šumu), v celém řešení o 23 % pomalejší. `step_by` tedy nebyl problém. Hypotéza: nulování slotů a víc větví na znak |
| tabulka `MIN_PERIOD` bez předčasného konce (s dělením řádků) | 78,6 vs. 69,3 bez tabulky | v celém řešení nepomohla, izolovaně ano (21,4 vs. 28,4). Nevysvětleno |
| tabulka bez předčasného konce v průchodu po bajtech | 46,8 vs. 43,8 | horší než předčasný konec + tabulka |
| SWAR na surových bajtech (kód ≤ 8 znaků jako jedno `u64`, posun o `8k` bitů, test nenulových bajtů `(v + 0x7f…) & 0x80…`) | 62,1 (s dělením řádků) | rychlejší než roviny ve stejném rámci (66,9), ale pomalejší než průchod po bajtech; funguje jen do 8 znaků a potřeboval by vlastní fallback |
| `match` na `\n` / `\r` / ostatní v průchodu po bajtech | 50,3 | nahrazeno jednou tabulkou (krok 6) |

Nápad „prořezávat kandidáty `p`“ už byl v naivní verzi: `find` končí u prvního platného `p` a
horní mez je délka kódu. Nový zisk to nepřineslo.

### Testy

`cargo test --bin 04` (9 testů části 1; testy části 2 jsou popsané níže):
- `test_part_one`: příklad ze zadání → 16, naivní i optimalizovaná verze;
- `test_min_period_examples`: příklady ze zadání + `r?g` → 3 (past „jen posun `p`“), `rr`, `rg`;
  naivní funkce i `Planes::min_period`;
- `test_planes_match_naive_on_generated_barcodes`: deterministický pseudonáhodný generátor (sdílený
  `advent_of_code::rng::XorShift`, bez knihovny `rand`), délky 1–64, 1/2/3/6 barev, 0–95 % `?`. Bitové roviny se musí shodnout
  s naivní verzí. Pokrývá tabulku (≤ 8) i obecnou cestu (9–64);
- `test_part_one_matches_naive_on_generated_input`: celé `part_one` vs. `part_one_naive` na
  vygenerovaném vstupu s délkami 1–100 a explicitně 63, 64, 65 (hranice `u64`);
- `test_long_barcodes_use_fallback`: kódy delší než 64 pozic (fallback na naivní verzi, i s `\r\n`);
- `test_input_shape`: prázdný vstup → 0, prázdné řádky, `\r\n`, chybějící koncový `\n`;
- `test_part_one_rejects_unknown_colours`: neznámý znak (i velké písmeno) → `None`;
- `test_whitespace_matches_naive`: obě verze odmítnou mezery a tabulátory (`None`) a ignorují
  `\r` kdekoli v řádku (`\r\n` funguje). Dřív tu byl **známý rozdíl** (naivní verze ořezávala
  mezery přes `trim` a `\r` ignorovala jen na konci řádku); po code review je naivní verze
  stejně přísná jako optimalizovaná (dělí podle `\n` a zahodí všechna `\r`), takže porovnávací
  testy hlídají i tohle. Na skutečný vstup to nemá vliv;
- `test_tables`: kontrola `MULTIPLES`, `MIN_PERIOD` a `CODE`.

### Benchmark a profilování

- `cargo bench --bench day04`: měří `min_period_naive`, `planes_parse` a `planes_min_period`
  (pomocné funkce izolovaně na všech kódech; `planes_min_period` jen na kódech do 64 pozic,
  delší `Planes::parse` odmítne a benchmark je přes `filter_map` vynechá, dřív by spadl na
  `unwrap`) a celé `part_one_naive` a `part_one`. Před měřením
  ověří, že obě verze dávají stejný výsledek. Výsledek `parse` jde přes `black_box`, jinak by
  kompilátor mohl stavbu rovin vynechat (viz výše).
- `cargo time 4`: 44,0 µs.
- `cargo solve 4 --dhat`: **0 B v 0 alokacích**. Roviny (`Planes`, 40 B) jsou na zásobníku,
  tabulky jsou `const` v binárce a vstup jen čteme. Alokovat by mohl jen fallback pro kódy
  delší než 64 pozic, a ty v našem vstupu nejsou. Report: `dhat-heap-04-part1.json`.
  Naivní verze přes DHAT neběží (`cargo solve` volá jen `part_one`). Podle kódu nealokuje
  (řádky jsou výřezy vstupu; jen řádek s `\r` se zkopíruje bez `\r`), měřené to ale není.

### Otevřené otázky

- Proč má stejná funkce v různých buildech opakovatelně jiný čas (`min_period_naive` 49 vs. 69 µs,
  finální algoritmus 38,6 vs. 43,8 µs)? Šlo by porovnat vygenerovaný strojový kód
  (`cargo asm` / `--emit asm`) nebo zkusit `codegen-units = 1`.
- Proč samotná tabulka `MIN_PERIOD` (bez předčasného konce) izolovaně pomohla, ale v celém
  řešení s dělením řádků ne? Rozdíl může být šum; přeměřit na nevytíženém stroji.
- Kolik stojí špatně předvídané větve na konci řádků? Šlo by ověřit čítači výkonu (na macOS
  např. Instruments), nebo zkusit hledat `\n` bez větví (SIMD/`memchr`) a periody počítat
  v druhém kroku.

### Výsledek

Na našem vstupu `<answer>` instrukcí (přijato na adventofcode.com 8. 12. 2026).

## Sekvenční přeměření

Tabulky výše vznikly pod zátěží (pět agentů měřilo souběžně). 8. 12. 2026 jsme všechny
benchmarky (`cargo bench --bench dayNN`, dny 1–8) spustili znovu postupně, jeden po druhém
(load average ≈ 2,5–4,5). Medián criterionu:

| Měření | Čas |
|---|---|
| `part_one_naive` | 110,2 µs |
| `part_one` | **43,95 µs** |
| `min_period_naive` (všechny kódy) | 48,7 µs |
| `Planes::parse` | 23,0 µs |
| `Planes::min_period` | 14,4 µs |

Závěry z tabulek výše platí; absolutní čísla se liší jen v jednotkách procent.

### Po zjednodušení (8. 12. 2026)

Znovu všech osm benchmarků postupně, jeden po druhém, nic jiného neběželo (load average
≈ 2,8–3,6), tentokrát **po zjednodušení kódu** (viz „Zjednodušení“ na konci). Obě části, medián
criterionu; tabulka výše zůstává jako historie.

| Měření | Čas |
|---|---|
| `part_one_naive` / `part_one` | 99,77 µs / **43,94 µs** |
| `part_two_naive` / `part_two` | 87,38 µs / **24,65 µs** |
| `flatten` / `search_filter4` | 15,39 / 9,94 µs |

## Část 2

**Úloha:** dokument z části 1 není seznam kódů, ale **jeden dlouhý kód**: řádky stačí spojit
(zahodit konce řádků). Hledáme opět nejkratší seznam instrukcí, tedy nejmenší periodu `p`, při které
má každá zbytková třída `i mod p` nejvýš jednu známou barvu. Formulace z části 1 platí beze změny,
jen kód už není krátký. Příklad ze zadání (14 řádků, po spojení 70 znaků) → `16`
(`data/examples/04-2.txt`).

Náš vstup po spojení: **20 000 pozic**, z toho 6 573 známých barev (33 %), zbytek `?`. Barvy jsou
zastoupené zhruba rovnoměrně (1 010–1 152 výskytů každé). Odpověď je <answer: see data/answers.txt>, tedy pro naivní hledání
1 871 neplatných kandidátů `p` a jeden platný.

### Kde je práce (změřeno skriptem v Pythonu, ještě před optimalizací)

- **Neplatné `p` padají hned.** Když procházíme třídu po třídě (pozice `r, r+p, r+2p, …`) a
  končíme u prvního konfliktu, pak 1 801 z 1 871 neplatných `p` selže už ve třídě 0, 65 ve třídě 1
  a 5 ve třídě 2. Všech 1 871 dohromady prohlédne jen **34 750 pozic** (průměrně ~19 na `p`).
- **Platné `p` musí projít všechno:** ověřit <answer: see data/answers.txt> znamená přečíst všech 20 000 pozic.
- Pořadí hraje roli: kdybychom místo po třídách šli po pozicích zleva doprava (`i = 0, 1, 2, …`,
  třída `i mod p`), našli bychom konflikt v průměru až po ~950 pozicích, celkem **1 779 016**
  prohlédnutých pozic, tedy 51× víc.

Z toho plyne návrh: neplatné `p` levně vyřadit po třídách a platné `p` ověřit co nejrychleji.

### Algoritmus (finální)

1. **Spojení** (`flatten`): jeden průchod po bajtech přes tabulku `CODE` z části 1. Barvy a `?`
   se uloží jako kódy 0–6 do jednoho `Vec<u8>`, `\n` a `\r` se přeskočí, cokoli jiného → `None`.
2. **Kandidáti `p = 1, 2, …`**, první, který projde oběma kontrolami, je odpověď (`p = délka`
   projde vždy):
   - **Levný filtr** (`classes_fit`): jen prvních `PREFIX_CLASSES = 4` tříd, každá krokem `p`
     (`step_by`), konec u prvního konfliktu. Na našem vstupu vyřadí všech 1 871 neplatných `p`.
   - **Úplná kontrola** (`period_fits`): kód rozdělíme na úseky délky `p` (`chunks(p)`). Pozice
     `j` v každém úseku patří do třídy `j`, takže stačí pole `slots` délky `p` (barva třídy `j`
     zatím, 0 = žádná) a úseky postupně „přikládat“ k němu: konflikt, když jsou obě hodnoty
     nenulové a různé, jinak `slot` převezme barvu. Vnitřní smyčka je **bez větvení** (`&` místo
     `&&`, `if` jako výběr hodnoty), takže ji kompilátor může převést na SIMD instrukce. Větví se
     jen jednou za úsek (předčasný konec). Pole `slots` je jedno, znovu používané.

Proč dvě kontroly: úplná kontrola je rychlá jen pro velké `p` (dlouhé úseky). Pro malé `p` jsou
úseky krátké (pro `p = 1` jeden bajt) a navíc v pořadí zleva doprava najde konflikt pozdě (viz výše).
Filtr po třídách je naopak rychlý pro neplatné `p`, ale pomalý pro ověření platného.

**Složitost:** spojení O(n). Hledání v nejhorším případě O(n · odpověď), tedy O(n²) (např. když
konflikty leží až daleko vpravo). Na našem vstupu je to ~19 pozic na neplatné `p` + jedna úplná
kontrola O(n). Paměť O(n): spojený kód + pole `slots` o `p` bajtech.

### Optimalizace a proč

> **Měřeno pod zátěží:** souběžně běželo dalších sedm agentů (load average během měření 3–20).
> Srovnávat má smysl jen čísla ze *stejného* běhu criterionu. Finální tabulka je ze dvou běhů po
> sobě (load ≈ 3–6), které se shodovaly do ~5 %. Lead vše přeměří postupně na klidnějším stroji.

**Celé řešení** (medián v µs, skutečný vstup):

| Krok | `part_two` | Co se změnilo |
|---|---|---|
| 1. naivní (`part_two_naive`) | 92,4 / 94,3 | `filter` + `collect` + kontrola `b"roygbv?".contains`, pak `min_period_naive` z části 1 |
| 2. `flatten` + kontrola všech tříd krokem `p` | 36,7 (pokusný build; ve finálním buildu `flatten` 15,7 + hledání 20,8 ≈ 36,5) | spojení přes tabulku `CODE`; hledání beze změny algoritmu |
| 3. **finální:** filtr 4 tříd + úplná kontrola po úsecích | **25,0 / 24,6** | platné `p` se ověří vektorově |

**Části zvlášť** (finální build, dva běhy po sobě, medián v µs):

| Měření | Běh 1 | Běh 2 |
|---|---|---|
| `flatten` (spojení + kódy) | 15,7 | 15,5 |
| `min_period_naive` na spojeném kódu (hledání v naivní verzi) | 37,2 | 37,8 |
| ověření jen odpovědi `p = <answer: see data/answers.txt>`: po třídách (`classes_fit` přes všechny třídy) | 11,0 | 11,5 |
| ověření jen odpovědi `p = <answer: see data/answers.txt>`: po úsecích (`period_fits`) | **0,81** | **0,81** |
| celé hledání: jen po třídách (krok 2) | 20,8 | 20,2 |
| celé hledání: jen po úsecích (žádný filtr) | 99,2 | 99,6 |
| celé hledání: filtr 1 třídy + úseky | 15,6 | 15,6 |
| celé hledání: **filtr 4 tříd + úseky (finální)** | **9,9** | **10,0** |
| celé hledání: filtr 16 tříd + úseky | 10,0 | 10,1 |

`cargo time 4` (35 000 opakování): **27,8 µs**. Celkem ≈ **3,7× rychleji** než naivní verze.

Proč a co jsme se naučili:
- **Naivní verze tráví většinu času přípravou, ne hledáním.** Hledání samo stojí ~37 µs, celek
  ~93 µs. Zbytek (~55 µs) je `filter` + `collect` a kontrola znaků přes `contains` (pro každý
  bajt průchod sedmi bajty), stejně jako v části 1. Tabulka `CODE` totéž zvládne za ~16 µs.
- **Ověření platného `p` po úsecích je 14× rychlejší než po třídách** (0,81 vs. 11 µs, stejná
  práce: 20 000 pozic). Po třídách je to <answer: see data/answers.txt> krátkých smyček po ~11 prvcích, s větví na každém
  prvku a skokem o <answer: see data/answers.txt> bajtů. Po úsecích je to 11 průchodů polem <answer: see data/answers.txt> bajtů, souvisle a bez
  větví. Hypotéza: kompilátor smyčku vektorizoval (16 bajtů naráz). 0,81 µs na 20 000 pozic je
  ~0,04 ns na pozici, a to by bez SIMD sotva šlo. Vygenerovaný strojový kód jsme ale
  **nekontrolovali**.
- **Bez filtru jsou úseky pomalé** (99 µs, 5× pomalejší než hledání jen po třídách a 10× než finální hledání): pro malá `p` jsou úseky krátké a pořadí zleva
  doprava najde konflikt pozdě (1,78 mil. pozic místo 34 750).
- **Velikost filtru:** 1 třída nechá projít 70 neplatných `p` a ty pak drahou kontrolou po úsecích
  stojí ~6 µs navíc. 4 třídy vyřadí na našem vstupu všechna neplatná `p` (podle Pythonu stačí 3);
  16 tříd nic dalšího nepřinese. Zvolili jsme 4: malá rezerva pro jiné vstupy, bez měřitelné ceny.
- **Teď převažuje spojení** (`flatten`, ~16 µs z ~25 µs). Hledání stojí ~10 µs, z toho ~9 µs je
  filtr pro 1 871 neplatných `p` (~5 ns na kandidáta).

#### Zamítnuté pokusy

| Pokus | Čas | Proč zamítnuto |
|---|---|---|
| bitové roviny z části 1 přes víc slov `u64` (`WidePlanes`: posun `k` = posun přes hranice slov, `p` platí, když žádný násobek není špatný posun) | celé řešení 91,3 vs. 36,7 (krok 2, stejný běh); stavba rovin 57,4, hledání 20,6 | stavba rovin pro 20 000 pozic je drahá (zápis do čtyř polí na každou pozici) a hledání nebylo rychlejší než po třídách |
| `flatten` bez větví (vždy zapsat, posunout index jen u barvy) | 16,2 vs. 16,0 a 16,5 vs. 16,6 (dva běhy) | žádný měřitelný rozdíl → zůstala jednodušší verze s `push` |
| jen úplná kontrola po úsecích, bez filtru | 99,2 vs. 9,9 | viz výše |
| filtr 1 třídy / 16 tříd | 15,6 / 10,0 vs. 9,9 | 1 třída je málo, 16 nepřináší nic |

Pokusné funkce (`WidePlanes`, `flatten_branchless`, `part_two_hybrid`) v repozitáři nezůstaly. Varianty
filtru jdou dál měřit přímo v benchmarku (`search_filter0/1/4/16`, `search_strided_only`).

Vedlejší pozorování: `min_period_naive` z části 1 (beze změny kódu) vyšel v tomto buildu 69,5 µs
místo 48,7 µs, `part_one` ale 44,5 µs jako dřív. Je to další případ jevu „různé buildy nejsou
srovnatelné“ popsaného u části 1; příčinu neznáme.

### Ověření výsledku

- `part_two_naive` a `part_two` dávají na skutečném vstupu stejně `<answer>` (benchmark to před měřením
  kontroluje přes `assert_eq!`).
- Nezávislý skript v Pythonu (mimo repozitář) dvěma jinými způsoby: (1) sestaví seznam <answer: see data/answers.txt>
  instrukcí ze známých barev jednotlivých tříd, rozvine ho na 20 000 pozic a zkontroluje každou
  známou barvu; (2) úplně jiný algoritmus: všechny špatné posuny přes bitové masky barev
  (velká celá čísla v Pythonu) a pak síto přes násobky. Oba dávají <answer: see data/answers.txt>, na příkladu 16.

### Testy

`cargo test --bin 04` (13 testů, z toho 4 pro část 2):
- `test_part_two`: příklad ze zadání (`data/examples/04-2.txt`) → 16, naivní i optimalizovaná
  verze;
- `test_part_two_edge_cases`: prázdný dokument a prázdné řádky → 0 (stejně jako v části 1;
  naivní `min_period_naive` by pro prázdný kód vrátil 1, proto je to ošetřené zvlášť), samé `?`,
  jedna barva, perioda přes konce řádků, `\r\n`, neznámý znak a mezera → `None`, `r` + 98× `?`
  + `g` → 2 (jediný špatný posun je 99, takže padnou všechny jeho dělitele; past „jen posun `p`“
  z části 1 ve velkém), opakované `rgbyov?` → 7;
- `test_period_checks_match_reference_for_every_p`: `period_fits` a `classes_fit` pro **každé**
  `p` (ne jen odpověď) vs. jednoduchá referenční funkce. Je to důležité, protože v `part_two` by
  filtr zakryl chybu úplné kontroly u neplatných `p`. Délky 1–100 včetně 64/65;
- `test_part_two_matches_naive_on_generated_input`: náhodné kódy (odpověď ≈ délka) i
  **periodické** dokumenty (náhodný základ délky 1/3/10/37 opakovaný dokola, část pozic
  přepsaná na `?`, rozsekaný na řádky 1–8 znaků), takže se testují i malé odpovědi (test hlídá,
  že odpověď je nejvýš perioda základu). Délky až 1 000.

### Benchmark a profilování

- `cargo bench --bench day04`: skupina `day04_part2` měří `flatten`, naivní hledání, ověření jen
  odpovědi oběma způsoby, celé hledání s různou velikostí filtru a celé `part_two_naive` a
  `part_two`. Před měřením ověří, že se obě verze shodují.
- `cargo time 4`: 27,8 µs (část 1: 43,3 µs).
- `cargo solve 4 --dhat`: **25 910 B ve 2 alokacích**, na konci 0 B. Report:
  `dhat-heap-04-part2.json`.
  - 24 038 B (v reportu alokace přes `Vec::with_capacity`): `flatten` rezervuje `input.len()` bajtů (celý vstup). Konce řádků (4 038 B) se do
    něj nezapíšou, takže ~16 % zůstane nevyužito; jedna alokace místo postupného zvětšování.
  - <answer: see data/answers.txt> B (v reportu alokace přes `reserve`, tedy `extend_from_slice`): pole `slots` pro úplnou kontrolu, přesně `p` = odpověď. To, že je to jediná další
    alokace, potvrzuje, že filtrem neprošlo žádné menší `p`. Jinak by se `slots` alokovalo
    dřív s menší kapacitou a pak zvětšovalo (víc bloků).
  - Naivní verze přes DHAT neběží (`cargo solve` volá jen `part_two`). Podle kódu alokuje jeden
    `Vec` se spojeným kódem (velikost se zvětšuje postupně), měřené to není.

### Otevřené otázky

- Je smyčka v `period_fits` opravdu vektorizovaná? Ověřit v `--emit asm` / `cargo asm`
  (stroj je `arm64`, tedy hledat vektorové instrukce NEON, např. `cmeq`, `bsl`).
- Spojení (`flatten`) je teď většina času. Šlo by kódy nevytvářet a pracovat přímo s ASCII
  (`?` místo 0) a kontrolu znaků udělat zvlášť porovnáním bez tabulky (to se vektorizuje), nebo
  kopírovat celé řádky (`extend_from_slice`). Řádky jsou ale krátké (2–8 znaků), takže zisk
  je nejistý. Nezkoušeno.
- Nejhorší případ je O(n²). Existuje vstup, kde filtr nepomůže (konflikty jen daleko vpravo
  ve vyšších třídách)? Šlo by to obejít výpočtem všech špatných posunů přes FFT (korelace barev,
  O(n log n)) a sítem přes násobky. Pro náš vstup zbytečné.
- Volba `PREFIX_CLASSES = 4` je naladěná na náš vstup.

### Výsledek

Na našem vstupu `<answer>` instrukcí (přijato na adventofcode.com 8. 12. 2026).

## Zjednodušení (8. 12. 2026)

Úklid kódu bez změny odpovědí (`tests/answers.rs`: 16/16). Criterion proti uložené baseline
z téhož dne (medián, µs, nic jiného neběželo).

- Jen testy: generátor kódů `barcode` bere sdílený `XorShift` místo vlastního LCG;
  `periodic_document` losuje délku řádku (1–8) přímo, „posouvací“ volání `barcode(seed, 1, 1, 0)`
  zmizelo. Testy pokrývají stejné délky, barvy a podíly `?`. Kód řešení beze změny.
