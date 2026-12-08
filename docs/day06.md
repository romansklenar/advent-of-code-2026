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

`cargo test --bin 06` (8 testů části 1; s částí 2 celkem 13, viz níže):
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

Na našem vstupu světlo `<answer>` (přijato na adventofcode.com 8. 12. 2026).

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

### Po zjednodušení (8. 12. 2026)

Znovu všech osm benchmarků postupně, jeden po druhém, nic jiného neběželo (load average
≈ 2,8–3,6), tentokrát **po zjednodušení kódu** (viz „Zjednodušení“ na konci). Obě části, medián
criterionu; tabulka výše zůstává jako historie.

| Měření | Čas |
|---|---|
| `part_one_naive` / `part_one` | 276,3 µs / **41,97 µs** |
| parse: naivní / finální | 228,2 / 40,9 µs |
| `part_two_naive` / `part_two` | 255,9 µs / **54,65 µs** |
| `locate_naive` / `unfold` / `locate` | 29,0 / 13,65 / 13,89 µs |

## Část 2

**Úloha:** mřížku je potřeba správně natočit. Sousední světla jsou od sebe stejně daleko
a dráty tvoří čtverečky, mřížku ale můžeme libovolně otočit a překlopit. Zadání určí, na jakých
souřadnicích (x, y) musí skončit světla `1`, `2` a `3` (tzv. kotvy); tím je natočení i posun dané.
Otázka: na jakých souřadnicích pak leží světlo `2026`? Odpověď je dvojice čísel ve tvaru `x,y`,
proto `part_two` vrací `Option<String>`.
Příklad ze zadání: stejná mřížka 3 × 3 jako v části 1, s jinými (malými) souřadnicemi kotev;
světlo `7` vyjde na `12,22`. Tento příklad je v testu přímo (kotvy jako konstanta v testu),
nový soubor v `data/examples/` nebyl potřeba.

Na našem vstupu existují všechna čtyři ID (`1`, `2`, `3`, `2026`).

### Algoritmus (finální)

Úloha má dvě poloviny:

1. **Rozložit mřížku** (graf → souřadnice sloupec/řádek každého světla). Rozložení je jednoznačné
   jen až na jedno z 8 natočení (4 otočení × překlopení); vybereme libovolné.
2. **Najít natočení a posun**, které převedou souřadnice kotev v našem rozložení na souřadnice ze
   zadání, a použít je na světlo `2026`.

**Rozložení (`Grid::unfold`), řádek po řádku z rohu:**
- Řádky 0 a 1 stavíme naráz, sloupec po sloupci („zip“): roh a jeho dva sousedé začínají řádek 0
  a řádek 1. Světlo pod `top[x]` je jediný dosud neumístěný společný soused `top[x]`
  a `bottom[x − 1]`; další světlo řádku 0 je jediný neumístěný soused `top[x]`. Řádek 0 končí
  světlem, které už žádného neumístěného souseda nemá → šířka.
- Proč ne nejdřív celý řádek 0 podél okraje? Okrajové světlo má 3 dráty a vnitřní 4, ale u mřížky
  vysoké 2 jsou všechna světla okrajová a podle počtu drátů nejde poznat, kam pokračovat. Zip
  ten problém nemá.
- Každý další řádek: světlo pod světlem nad ním je jeho jediný neumístěný soused.
- **Kontrola:** všechna světla jsou umístěná a každé má drát k levému a hornímu sousedovi a přesně
  tolik drátů, kolik jeho pozice v obdélníku dovoluje (4 minus počet okrajů). Pak jsou dráty
  přesně dráty mřížky (všechny dráty mřížky existují a víc jich být nemůže), takže rozložení je
  správné bez ohledu na to, co se v předchozích krocích vybralo „první“. Funguje to pro libovolný
  obdélník aspoň 2 × 2, nejen lichý čtverec.

**Natočení (`transform`) přímým výpočtem:** rozdíly souřadnic `d₁, d₂` (od kotvy 1 ke kotvám 2
a 3 v našem rozložení) a `t₁, t₂` (totéž v zadání) musí splňovat `M · d = t`, kde `M` je matice
2 × 2. Tedy `M = T · D⁻¹ = T · adj(D) / det(D)` (počítáno celočíselně v `i128`, dělení musí
vyjít beze zbytku). Výsledek `M` musí být jedno z 8 natočení: prvky 0 nebo ±1, sloupce délky 1
a na sebe kolmé. Jinak `None`. Pak `pozice = kotva₁ + M · (světlo − kotva₁)`.

**Rozhodnutí o rozsahu:** zadání mluví jen o otočení a překlopení, takže povolujeme jen 8
natočení (měřítko 1, bez šikmého otočení). Na našem vstupu vyšlo `M = −I` (otočení o 180°),
nezávislý skript v Pythonu (viz níže) řeší obecnou lineární mapu a dostal totéž. Kotvy ležící
v mřížce na jedné přímce obě verze odmítnou (`None`): natočení pak nemusí být jednoznačné
(překlopení podél té přímky kotvy nezmění). Kotvy ze zadání na jedné přímce neleží, takže se
nás to netýká.

**Složitost:** parsování O(délka vstupu) (stejné jako v části 1), rozložení O(počet světel)
× nejvýš 4 dráty, hledání 4 ID O(1) (od 8. 12. 2026 přes index ID → uzel, který si `Grid` ponechá z parsování;
předtím jeden průchod O(počet světel)), natočení O(1).
Paměť: O(počet světel), 8 alokací (viz DHAT).

**Naivní verze** (`part_two_naive` = `Lights::parse` + `locate_naive`): souřadnice z **dvou BFS**:
z rohu `c` a z nejbližšího jiného rohu `c₂` (leží na stejné straně, `L` drátů daleko). Pro světlo
ve sloupci `x` a řádku `y` je vzdálenost od `c` rovna `x + y` a od `c₂` rovna `L − x + y`, takže
`x = (d₁ − d₂ + L) / 2`, `y = (d₁ + d₂ − L) / 2`. Natočení hledá **zkoušením všech 8 matic**:
posun určí kotva 1, kotvy 2 a 3 musí sedět, sedět musí právě jedna matice. ID → uzel hledá
lineárně (`position`). Obě poloviny jsou tedy jiné než ve finální verzi, takže test „naivní ==
finální“ hlídá rozložení i výpočet natočení.

### Ověření odpovědi

- `cargo solve 6 --release`: `<answer>`; naivní i finální verze dávají na skutečném vstupu totéž
  (benchmark to před měřením ověřuje `assert`em, a to jak `locate_naive == locate`, tak
  `part_two_naive == part_two`).
- **Nezávislý skript** v Pythonu (spuštěný `python3 -I`, uložený jen mimo repozitář): vlastní
  parser, rozložení řádek po řádku s okrajovou chůzí podle počtu drátů (funguje pro mřížku vyšší
  než 2), obecná lineární mapa přes zlomky (`fractions.Fraction`) bez omezení na 8 natočení.
  Výsledek: rozměr 41 × 41, `M = [[−1, 0], [0, −1]]`, světlo `2026` → `<answer: see data/answers.txt>`; na příkladu
  `(12, 22)`. Že obecná mapa vyšla přesně jako jedno z 8 natočení, je dobrý signál, že rozložení
  je správné (špatné rozložení by dalo nějakou „křivou“ matici).

### Optimalizace a proč

Časy z criterionu (µs, medián), **měřeno pod silnou zátěží** (paralelně 7 dalších agentů, load
average 12–17). Absolutní čísla kolísají o desítky procent; porovnávat se dají jen řádky ze
stejného běhu. Graf je u `locate*` a `unfold` už naparsovaný (parsování je stejné jako
v části 1).

| Měření | běh 1 | běh 2 (po předalokaci v `unfold`) |
|---|---|---|
| `locate_naive` (2 × BFS + 8 matic) | 44,0 | 33,1 |
| `unfold` (jen rozložení) | 16,2 | 13,9 |
| `unfold` bez kontroly (dočasná varianta, smazaná) | 9,0 | – |
| `locate` (rozložení + 4 ID + natočení) | 18,9 | 15,9 |
| `part_two_naive` | 284 | 266 |
| **`part_two`** | **78** | **63** |

Míra šumu: `locate_naive` se mezi běhy změnil ze 44,0 na 33,1 µs, ačkoli jeho kód zůstal stejný.

`cargo time 6`: část 2 **61,6 µs** (část 1 46,8 µs), pod zátěží.

Proč:
- **Většina zrychlení celé části 2 (≈ 270 → ≈ 65 µs, ≈ 4×) je parser z části 1** (naivní
  `Lights::parse` ~240–330 µs vs. `Grid::parse` ~45–55 µs). Samotné hledání pozice je proti
  parsování malé.
- **Rozložení řádek po řádku místo 2 × BFS:** ~2–2,5× rychlejší (33–44 → 16–19 µs). Obojí je
  O(počet světel), rozdíl je v konstantě: BFS projde každé světlo dvakrát s frontou `VecDeque`
  a seznamy `Vec<Vec<usize>>`, rozložení jednou po plochém `[u32; 4]`. Kolik z toho je datová
  struktura a kolik algoritmus, jsme zvlášť neměřili (hypotéza: v části 1 dala samotná plochá
  struktura u BFS 47 → 28 µs, tedy podobný poměr).
- **Výpočet `M` místo zkoušení 8 matic:** zvlášť neměřeno; odhad (hypotéza) je rozdíl v desítkách
  ns, tedy zanedbatelný. Důvod byl hlavně mít ve finální verzi jiný postup než v naivní, aby se
  navzájem kontrolovaly.
- **Předalokace v `unfold`** (`top` rovnou s kapacitou pro celé rozložení, `bottom` pro jeden
  řádek čtverce): alokace 19 → 8 (DHAT). Časově 16,2 → 13,9 µs, ale každé číslo je z jiného běhu
  pod jinou zátěží, takže zrychlení **není prokázané**.

Zamítnuto / nezkoušeno:
- **Vynechat kontrolu rozložení** (`unfold_unchecked`, dočasná varianta): 9,0 vs. 16,2 µs ve
  stejném běhu, tj. kontrola stojí ~7 µs (~10 % celé `part_two`). Ponechali jsme ji: bez ní by
  poškozený vstup (chybějící nebo navíc drát) mohl tiše dát špatnou odpověď místo `None`
  a důkaz „rozložení je správné, ať se vybralo cokoli“ stojí právě na ní.
- **Skončit rozkládání, jakmile jsou umístěná 4 potřebná světla:** nezkoušeno; ušetřilo by
  v průměru asi polovinu `unfold`, ale zase bez kontroly celé mřížky.
- **Obecné podobnostní zobrazení** (jiné měřítko, šikmo otočená mřížka): vědomě nepodporujeme,
  zadání mluví jen o otočení a překlopení; obě verze takové kotvy odmítnou (`None`), test
  „dvojnásobná vzdálenost“ a „šikmá mřížka“.

### Rozdíly v chování naivní a rychlé verze

Na platné obdélníkové mřížce (aspoň 2 × 2) se shodují, včetně odmítnutí kotev na přímce,
chybějícího ID a kotev, které nesedí. Rychlá verze navíc odmítne graf, který není mřížka
(drát navíc, chybějící drát, druhá oddělená část, trojúhelník, cesta); naivní na takovém vstupu
může vrátit nějakou pozici (netestujeme, je to referenční verze pro platné vstupy). Rozdíly
parserů (duplicitní drát, mezery) platí stejně jako v části 1.

### Testy

`cargo test --bin 06`: celkem **13 testů** (8 z části 1, přepsaný `test_part_two` a 4 nové):
- `test_part_two_example`: příklad ze zadání, světlo `7` → `(12, 22)` a navíc všech 9 světel
  příkladu (pozice spočítané ručně z obrázku), obě verze;
- `test_part_two`: skutečné kotvy na mřížce příkladu nesedí (světla 1 a 3 by byla moc daleko) →
  `None` u `part_two` i `part_two_naive`;
- `test_part_two_edge_cases`: cíl je sám kotva; cíl neexistuje; kotva neexistuje; kotvy na jedné
  přímce (levý sloupec 4, 1, 3); dvakrát stejná kotva; dvojnásobná vzdálenost; šikmá mřížka;
- `test_part_two_rejects_broken_grids` (rychlá verze): prázdný a rozbitý vstup, pět drátů,
  úhlopříčný drát navíc (ten odmítne už parser kvůli pátému drátu), drát navíc mezi dvěma rohy
  (`4-2`) a přes prostřední řádek (`1-5`), které parser pustí a zachytí je až kontrola
  v `unfold`, chybějící drát, oddělená druhá část, trojúhelník, cesta;
- `test_part_two_matches_naive_on_generated_grids`: obdélníky 2 × 2, 3 × 3, 2 × 5, 5 × 2, 4 × 7,
  10 × 3, 9 × 9, 41 × 41, každý se všemi 8 natočeními a s malými ID, ID ≥ 2²⁰ i ≥ 2⁴⁰; náhodné
  kotvy (ne na přímce), náhodný cíl a posun včetně záporných souřadnic. Obě verze musí vrátit
  pozici, kterou generátor zná. Generátor z části 1 jsme rozšířili tak, aby vracel i rozmístění
  ID (`generate_layout`); testy části 1 se nezměnily.
- Kontrola, že testy něco hlídají: záměrná chyba ve znaménku ve `transform` shodila 2 testy
  (příklad a generované mřížky); pak vráceno.

### Benchmark a profilování

- `cargo bench --bench day06`: nově `locate_naive`, `unfold`, `locate`, `part_two_naive`,
  `part_two` (jen na skutečném vstupu, příklad ke skutečným kotvám nesedí). Před měřením ověří,
  že naivní a rychlá verze dávají stejný výsledek.
- `cargo solve 6 --dhat` → `dhat-heap-06-part2.json`:

| Verze | celkem | alokací | špička |
|---|---|---|---|
| naivní | 348 788 B | 1 737 | 179 024 B v 1 687 blocích |
| finální | **71 572 B** | **8** | 57 948 B ve 4 blocích |

  - **Finální:** 4 alokace parseru stejně jako v části 1 (57 948 B), `pos` (pozice každého
    světla, 1 681 × 4 B = 6 724 B), `top`/rozložení (6 724 B), `bottom` (jeden řádek,
    42 × 4 B = 168 B) a výsledný `String` (8 B). Špička je ještě během parsování: pomocný
    `DenseIndex` (14 048 B) se uvolní před rozkládáním, takže graf + rozložení (~57,5 kB) ji
    nepřekročí. Před předalokací v `unfold` to bylo 72 404 B v 19 blocích (postupné zvětšování
    `top` a `bottom`).
  - **Naivní:** 1 681 seznamů sousedů jako v části 1, `HashMap` a vektory `ids`/`neighbours`
    (postupné zvětšování), 2 pole vzdáleností z BFS (2 × 13 448 B) + fronty, a `Vec<Point>`
    se souřadnicemi (65 472 B v 10 blocích: `collect` z iterátoru `Option` nezná předem délku,
    takže pole roste zdvojováním).

### Otevřené otázky

- Proč `unfold` trvá ~14–16 µs na 1 681 světel (~8–10 ns na světlo)? Hypotéza: náhodný přístup
  k `pos` a `neighbours` (čísla uzlů jsou v pořadí ze vstupu, ne v pořadí mřížky) a kontroly mezí
  polí. Neprofilováno.
- Čísla jsou z velmi vytíženého stroje; vedoucí agent benchmarky později spustí znovu sekvenčně.

### Výsledek

Na našem vstupu světlo `2026` leží na `<answer>` (přijato na adventofcode.com 8. 12. 2026).

## Zjednodušení (8. 12. 2026)

Úklid kódu bez změny odpovědí (`tests/answers.rs`: 16/16). Criterion proti uložené baseline
z téhož dne (medián, µs, nic jiného neběželo).

- `Lights::corners()` sdílí `middle_naive` i `coordinates`; `turn(m, p)` (generická, `i64`
  i `i128`) nahrazuje tři ručně rozepsané vzorce otočení (naivní verze, `transform`, test).
  Záloha pro velká ID je `FxHashMap` místo std `HashMap`.
- **Přijato:** `Grid` si z parsování ponechá index ID → uzel (`DenseIndex` nebo `FxHashMap`),
  takže `nodes_of` hledá 4 ID za O(1) místo průchodu všemi světly. `locate` 15,21 → 13,80 µs
  (−10 %), `part_two` 58,2 → 57,8 µs; `parse` 42,5 → 42,3 a `part_one` 45,0 → 43,5 µs (šum).
