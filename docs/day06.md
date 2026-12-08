# Den 6: Obscured Airfield

Řešení: [`src/bin/06.rs`](../src/bin/06.rs) · benchmark: [`benches/day06.rs`](../benches/day06.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

## Část 1

**Úloha:** světla letiště tvoří čtvercovou mřížku a každé je spojené drátem se sousedy
vodorovně a svisle (ne úhlopříčně). Vstup je zamotaný: každý řádek říká „světlo `A` je spojené
se světly `B, C, …`“ (seznam může být i prázdný), spojení platí oběma směry a pořadí řádků ani
čísla světel nic neprozrazují. Najdi ID světla přesně uprostřed mřížky.
Příklad ze zadání: 3 × 3 světla, uprostřed je světlo `6`.

Náš vstup (ověřeno skriptem): 1 569 řádků, 1 681 světel (mřížka 41 × 41), 3 280 drátů = přesně
2 · 41 · 40, takže **každý drát je ve vstupu uvedený jen jednou** (z jedné strany). ID **nejsou
souvislá**: 1 681 různých čísel v rozsahu 1..=2026. 112 světel nemá vlastní řádek, objevují se
jen v seznamech jiných světel.

### Algoritmus (finální: chůze po úhlopříčce)

1. **Parsování** (`Grid::parse`) po bajtech: číslo se čte v jedné těsné smyčce
   (`read_number`), pak se očekává `-` a seznam čísel oddělených čárkami. Každé ID dostane
   pořadové číslo uzlu 0..n přes `DenseIndex` (obyčejný `Vec`, kde `index[id]` = uzel).
2. **Sousedé** jsou pevné pole `[u32; 4]` + počet drátů (`degree`) v jednom plochém `Vec`:
   v mřížce má světlo nejvýš 4 dráty. Pátý drát znamená „to není mřížka“ → `None`.
3. **Kontroly:** počet světel musí být `n²` pro liché `n ≥ 3` a právě 4 světla mají 2 dráty
   (rohy).
4. **Chůze po úhlopříčce** (`middle`): z rohu `(0,0)` na `(1,1)`, `(2,2)`, … Jeden krok
   (`diagonal_step`): ze světla `here`, kam jsme přišli z předchozího světla na úhlopříčce
   `prev`, vedou „dopředu“ právě dva sousedé, ti, kteří *nejsou* sousedy `prev`. Tito dva
   mají kromě `here` právě jednoho společného souseda, a to je další světlo na úhlopříčce.
   V rohu (`prev` není) jsou dopředu oba sousedé.
5. Po `(n − 1) / 2` krocích stojíme uprostřed. Chůzi ale dokončíme až do `n − 1` kroků a
   ověříme, že skončila v protějším rohu. Tím odmítneme obdélník, který má náhodou `n²`
   světel (např. 3 × 27 = 81 = 9²): tam chůze narazí na okraj dřív a krok selže.

**Složitost:** parsování O(délka vstupu), kontrola rohů O(počet světel), chůze O(n) kroků po
nejvýš 4 × 4 porovnáních. Paměť: O(počet světel), 4 alokace.

Naivní verze (`part_one_naive`, `Lights::parse` + `middle_naive`): `lines()` + `str::parse`,
`HashMap` z ID na uzel, `Vec<Vec<usize>>` jako seznamy sousedů, BFS ze všech čtyř rohů a pak
hledání světla, které má ke všem rohům stejnou vzdálenost. O(počet světel + drátů) na jedno
BFS, celkem 4 BFS.

### Optimalizace a proč

Časy z criterionu (µs) na skutečném vstupu, **měřeno pod zátěží** (paralelně běželi další
4 agenti, load average ≈ 7–9). Absolutní čísla proto kolísají i o ±20 % mezi běhy; porovnávat
má smysl jen řádky ze stejného běhu. Mezikroky jsou z jednoho společného běhu se všemi
variantami (dočasné funkce, po měření smazané), finální řádek z posledního běhu.
Podle vedoucího agenta trvalo první studené `cargo solve 6 --release` naivní verze ~0,5 ms (sami jsme neměřili).

**Parsování:**

| Krok | parse | Co se změnilo |
|---|---|---|
| 1. naivní (`Lights::parse`) | 239 | `lines()`, `str::parse`, `HashMap`, `Vec<Vec<usize>>`, `contains` proti duplicitám |
| 2. stavový automat po bajtech + `HashMap` + `[u32; 4]` | 205 | jen jiný parser a ploché sousedství |
| 3. + `DenseIndex` místo `HashMap` | 78 | ID → uzel jedním čtením z `Vec` |
| 4. kurzorový parser (`read_number`) + předalokace | 50 | jedna těsná smyčka na číslo místo `match` na každý bajt |
| 5. **finální:** bez kontroly duplicitních drátů | **40** (46 v posledním běhu) | `connect` jen zapíše oba směry |
| pro srovnání: jen přečíst všechna čísla | 22 | spodní hranice parseru (`tokenize_only`) |

**Hledání středu (graf už naparsovaný):**

| Varianta | čas | Co dělá |
|---|---|---|
| `middle_naive` (`Vec<Vec>`) | 47 | 4 × BFS s `VecDeque` |
| 4 × BFS na plochém `[u32; 4]` | 28 | stejný algoritmus, lepší datová struktura |
| 2 × BFS ze dvou rohů na stejné straně | 15 | viz níže |
| **`middle`: chůze po úhlopříčce** | **1,1–1,5** | O(n) kroků místo O(n²) |

**Celkem (poslední běh):** `part_one_naive` 309 µs → `part_one` **48 µs** (≈ 6,4×).

Proč a co jsme se naučili:
- **`HashMap` byla hlavní brzda.** Samotná výměna `HashMap` za `Vec` indexovaný ID ušetřila
  ~125 µs ze 205 (krok 2 → 3). Pravděpodobná příčina (hypotéza, zvlášť neměřeno): standardní
  `HashMap` v Rustu používá hashovací funkci SipHash, která je odolná proti útokům, ale na
  krátké klíče pomalá; k tomu hledání v tabulce. Tady
  jsou ID malá čísla (max. 2026), takže `index[id]` stačí. Pro obecnost: ID nad `DENSE_LIMIT`
  (2²⁰) parser zahodí rozpracovaný výsledek a začne znovu s `HashMap` (test to ověřuje
  s ID ≥ 2⁴⁰). Rychlejší hash (např. FxHash) jsme nezkoušeli, vyžadoval by novou závislost.
- **Ploché sousedství** `[u32; 4]` místo `Vec<Vec<usize>>`: žádná alokace na každé světlo
  (naivní verze jich dělá 1 681, viz DHAT), sousedé leží v paměti za sebou a `u32` je
  poloviční. Na BFS to dalo 47 → 28 µs; ta varianta ale zároveň měnila frontu (`Vec` s indexem
  místo `VecDeque`) a vzdálenosti `u32` místo `usize`, takže podíl jednotlivých změn neznáme.
  V parsování (krok 1 → 2) úsporu „schoval“ čas `HashMap`.
- **Kurzorový parser (krok 4):** stavový automat (`match` na každý bajt, `Option<u64>` pro
  rozpracované číslo, sloučený konec řádku a čárka) byl o ~28 µs pomalejší. Kurzorová verze
  má pro číslo jednu krátkou smyčku `while digit <= 9` a o struktuře řádku rozhoduje jen
  jednou na číslo; že právě tohle je důvod zrychlení, je hypotéza (strojový kód jsme
  neprohlíželi). Spodní hranice (jen číst čísla) je 22 µs, takže stavba grafu stojí ~20 µs.
- **Bez kontroly duplicit (krok 5):** ~20 % rychlejší (50 → 40 µs, ve dvou opakovaných bězích
  38–40 vs. 48–52 µs). Pokus zrychlit kontrolu porovnáním celého pevného pole
  (`neighbours[a].contains(&b)`, bez řezu proměnné délky) nepomohl měřitelně. Proč ta kontrola
  stojí tolik (podmíněný skok, závislost na načtené délce?), jsme **neověřovali**, je to
  hypotéza. Vstup uvádí každý drát jednou, takže kontrola je zbytečná. Následek: drát uvedený
  dvakrát zvýší počet drátů; uprostřed mřížky to dá 5 drátů → `None` (test
  `test_part_one_repeated_wire`), naivní verze ho přeskočí. Že duplicitní drát nikdy nevede
  ke *špatné* odpovědi (jen k `None` nebo ke správné), jsme si promysleli pro úhlopříčku
  (vnitřní světla by měla 5 drátů), ale **neověřili** pro všechny případy.
- **2 × BFS místo 4:** světla ve vzdálenosti `n − 1` od rohu leží na jedné úhlopříčce.
  Pozor, **dva protilehlé rohy nestačí**: od obou je to stejná úhlopříčka (v příkladu 3 × 3
  jsou to tři kandidáti). Dva rohy na stejné straně dají dvě různé úhlopříčky, které se
  protnou právě uprostřed. Poloviční práce → poloviční čas (28 → 15 µs).
- **Chůze po úhlopříčce** je jiný algoritmus: místo prohledání všech 1 681 světel projde
  jen 40 kroků. Ze zbývající ~1 µs je většina průchod všemi světly kvůli kontrole rohů
  (hypotéza, neměřili jsme zvlášť). Teď je hledání středu zanedbatelné a celý čas je parser.

Zamítnuto:
- **Stavový automat po bajtech** (krok 2/3) – nahrazen kurzorovým parserem (krok 4).
- **Kontrola přetečení** (`checked_mul`/`checked_add` → `wrapping_*` + limit 19 číslic):
  48,2 vs. 50,0 µs, v rámci šumu, takže zůstala bezpečná varianta s kontrolou.
- **Předalokace:** 50,0 (s ní) vs. 54,6 µs (bez ní), v jiném běhu obráceně 59,7 vs. 52,8 µs:
  měřitelně nepomáhá. Ponechali jsme ji kvůli menšímu počtu alokací (4 místo ~40; počet bez
  předalokace jsme v DHAT neměřili, je to odhad podle zdvojování kapacity).
- **4 × BFS a 2 × BFS na plochém grafu** – překonány chůzí po úhlopříčce.

Nezkoušeno: použít ID přímo jako číslo uzlu (bez přečíslování, pole velikosti max. ID + 1),
sloučit `neighbours` a `degree` do jedné struktury, rychlejší hash. Odhad úspory je nejvýš
jednotky µs z ~45; parser je už jen 2× nad spodní hranicí samotného čtení čísel.

### Rozdíly v chování naivní a rychlé verze

Na platné liché čtvercové mřížce se shodují (testy). Liší se na neplatných vstupech:
- **lichý obdélník** (3 × 5, 3 × 27): naivní najde střed obdélníku (je stejně daleko od všech
  rohů), rychlá vrátí `None`;
- **drát uvedený dvakrát:** naivní ho přeskočí, rychlá ho započítá (typicky → `None`);
- **mezery kolem ID:** naivní je ořízne (`trim`), rychlá vrátí `None`; `\r\n` zvládnou obě.

### Testy

`cargo test --bin 06` (9 testů):
- `test_part_one`: příklad 3 × 3 → `6`;
- `test_part_one_5x5`: ručně postavená mřížka 5 × 5 → `13`;
- `test_part_one_matches_naive_on_generated_grids`: generované mřížky 3, 5, 7, 9, 15, 41
  (náhodná ID s mezerami a v náhodném pořadí, každý drát jednou z náhodné strany, řádky
  zamíchané); vždy s malými ID (`DenseIndex`) i s ID ≥ 2²⁰ a ≥ 2⁴⁰ (záloha přes `HashMap`).
  Obě verze musí vrátit světlo, o kterém generátor ví, že je uprostřed. Náhodu dává malý
  deterministický xorshift (projekt nemá závislost `rand`);
- `test_part_one_rejects_even_grid`, `test_part_one_rejects_even_and_non_square_grids`:
  2 × 2, 4 × 4, 6 × 6, 1 × 9 → `None` u obou verzí; 5 × 3 a 27 × 3 → rychlá `None`, naivní střed;
- `test_part_one_rejects_malformed_input`: prázdný vstup, samotné světlo, dvě pomlčky, chybějící
  pomlčka, nečíselné ID, ID mimo `u64`, drát sám na sebe, pět drátů;
- `test_part_one_line_endings_and_empty_items`: `\r\n`, prázdné řádky, prázdná položka `9,,8`;
- `test_part_one_repeated_wire`: zdokumentovaný rozdíl u duplicitního drátu.

### Benchmark a profilování

- `cargo bench --bench day06`: měří `parse_naive`, `parse`, `middle_naive`, `middle`,
  `part_one_naive`, `part_one`. Před měřením ověří, že obě verze dávají stejný výsledek.
- `cargo time 6`: ~56 µs (pod zátěží); `cargo solve 6 --release`: ~100 µs (jedno studené
  spuštění).
- `cargo solve 6 --dhat` (report `dhat-heap-06-part1.json`):

| Verze | celkem | alokací | špička |
|---|---|---|---|
| naivní | 312 300 B | 1 741 | 173 760 B v 1 690 blocích |
| finální | **57 948 B** | **4** | 57 948 B |

  - **Naivní:** 1 681 alokací jsou seznamy sousedů, jeden `Vec<usize>` na každé světlo. První
    vložení alokuje kapacitu 4 × 8 B = 32 B a víc než 4 sousedé nejsou, takže už nerostou
    (1 681 × 32 B = 53 792 B). Zbylých 60 alokací: postupné zvětšování `HashMap` a vektorů
    `ids` a `neighbours`, 4 pole vzdáleností z BFS (každé 1 681 × 8 B = 13 448 B) a fronty
    `VecDeque`. Podrobné rozdělení zbylých 60 jsme v reportu nerozebírali.
  - **Finální:** přesně 4 předalokované vektory podle odhadu 21 064 B / 12 + 1 = 1 756 světel:
    `ids` 1 756 × 8 B = 14 048 B, `neighbours` 1 756 × 16 B = 28 096 B, `degree` 1 756 B
    a `DenseIndex` 3 512 × 4 B = 14 048 B, součet 57 948 B. Nic dalšího se nealokuje, ani
    při chůzi.

### Otevřené otázky

- Proč kontrola duplicit stála ~10 µs (krok 5)? Chtělo by to prohlédnout vygenerovaný
  strojový kód nebo profilovat (`cargo instruments`, `samply`).
- Čísla jsou z vytíženého stroje; vedoucí agent benchmarky později spustí znovu sekvenčně.

### Výsledek

Na našem vstupu světlo `<answer>` (zatím neodesláno).

## Sekvenční přeměření

Tabulky výše vznikly pod zátěží (pět agentů měřilo souběžně). 8. 12. 2026 jsme všechny
benchmarky (`cargo bench --bench dayNN`, dny 1–8) spustili znovu postupně, jeden po druhém
(load average ≈ 2,5–4,5). Medián criterionu:

| Měření | Čas |
|---|---|
| `part_one_naive` | 278 µs |
| `part_one` | **44,1 µs** |
| parse: naivní / finální | 225,5 / 43,2 µs |
| hledání středu: naivní / finální | 47,1 µs / 0,96 µs |

Závěry z tabulek výše platí; absolutní čísla se liší jen v jednotkách procent.

## Část 2

Odemkne se až po odeslání správné odpovědi na část 1.
