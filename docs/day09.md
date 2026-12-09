# Den 9: Peaceful Parlor

Řešení: [`src/bin/09.rs`](../src/bin/09.rs) · benchmark: [`benches/day09.rs`](../benches/day09.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

Postup „od dne 9“: nejdřív vyřešit, projít příklady, nezávisle ověřit a odeslat. Optimalizace,
benchmark, review a tato dokumentace přišly až po přijetí obou odpovědí. Obě hvězdy byly
odeslané a přijaté 9. 12. 2026 mezi 6:01 a 6:04.

## Část 1

**Úloha:** máme mřížku políček. Políčko je buď překážka (`#`), nebo cesta (spoj), která vede
přesně do dvou ze čtyř směrů: `|` nahoru a dolů, `-` vlevo a vpravo a čtyři rohy `F`, `7`, `L`,
`J`. U části políček tvar známe, ostatní jsou poškozená (`.`). Spoje na sebe musí navazovat:
když políčko vede doprava, jeho pravý soused vede doleva, a naopak. Ven z mřížky a do
překážky nevede nic. Úkolem je dovodit tvary tolika poškozených políček, kolik jde, a sečíst
„čas tisku“ všech známých políček. Ten je součinem ceny tvaru (`|` 2, `-` 3, `F` 5, `7` 7,
`L` 11, `J` 13) a poziční váhy `1 + řádek + 1000 · sloupec`, přičemž řádky i sloupce se počítají
od nuly.

Zadání má tři příklady: 6 × 6 s výsledkem 290 521, 3 × 3 už vyplněný s výsledkem 50 104
a 10 × 10 s výsledkem 1 853 455. Leží v `data/examples/09.txt`, `09-2.txt` a `09-3.txt`.

Náš vstup má 140 × 140 políček: 584 překážek, 5 784 známých tvarů a 13 232 poškozených políček.

### Algoritmus 1: zužování množin tvarů (`part_one_naive`, `deduce_naive`)

Každé políčko má množinu tvarů, které jsou ještě možné, uloženou jako 6bitovou masku. Poškozené
políčko začíná se všemi šesti tvary, známé s jedním, překážka nemá žádný. Pro každé políčko
a každý směr se zeptáme, zda soused v tom směru *může* vést zpátky k nám (ano/ne). Ponecháme
jen tvary, jejichž odpověď „vedu tím směrem“ některá ze sousedových možností připouští. Okraj
i překážka odpovídají jen „ne“.

Celou mřížku procházíme pořád dokola, dokud se něco mění. Tomu se odborně říká *hranová
konzistence* (arc consistency, AC). Na konci sečteme políčka, kterým zbyl jediný tvar. Sedí to
na všech třech příkladech a na našem vstupu stačí 16 průchodů mřížkou.

Složitost je O(průchody · políčka). Průchodů může být v nejhorším případě až O(políčka), když
informace „putuje“ přes celou mřížku po jednom políčku na průchod.

### Algoritmus 2 (finální): pravidlo „stupeň 2“ na hranách (`part_one`, `Board`)

Klíčové pozorování: množina tvarů políčka je vždy tvaru „dvojice ze směrů, které nejsou
zakázané, obsahující všechny vynucené“. Každé zúžení podle souseda totiž jen rozhodne jeden
spoj mezi dvěma políčky: buď vede, nebo nevede. Stačí tedy pracovat se *spoji* (hranami mezi
sousedními políčky). Každý je ve stavu neznámo / zapojeno / nezapojeno a pro každé volné
políčko platí jediné pravidlo:

- má-li už 2 zapojené spoje, zbylé neznámé spoje jsou nezapojené;
- jsou-li zapojené a neznámé dohromady přesně 2, neznámé jsou zapojené;
- víc než 2 zapojené nebo méně než 2 možné je spor.

Tvar políčka je známý právě tehdy, když má 2 zapojené spoje. Je to stejná dedukce jako
v algoritmu 1, jen formulovaná jinak. Testy porovnávají obě verze na 210 generovaných deskách.

### Optimalizace a proč

| Krok | Čas `part_one` (benchmark) | Proč pomohl |
|---|---|---|
| naivní: masky tvarů, opakované průchody (`part_one_naive`) | 3,30 ms | výchozí stav |
| hrany + fronta políček + plochá mřížka s rámečkem (`part_one`) | 356 µs (9,3×) | body 1–3 níže |
| bez zbytečné práce ve frontě (po `/simplify`) | 268 µs (13×) | body 4–5 níže |

1. **Fronta místo průchodů.** Naivní verze kontroluje v každém ze 16 průchodů všech 19 600
   políček, i když se v pozdějších průchodech mění jen pár z nich. Teď se do fronty dostane
   políčko jen tehdy, když se změnil některý z jeho spojů. Každé políčko se tak zpracuje
   jen tolikrát, kolikrát se kolem něj něco změnilo.
2. **Rámeček z překážek.** Mřížka je uložená jako jedno pole o šířce `sloupce + 2` s řádkem
   a sloupcem překážek kolem dokola. Každé volné políčko má díky tomu všechny 4 spoje a nejsou
   potřeba kontroly mezí. Spoje políčka `id` jsou `id - 1`, `id` (vodorovné) a
   `size + id - width`, `size + id` (svislé), takže stačí sčítat, bez dělení a `Option`.
3. **Spoje místo masek tvarů.** Jeden zápis do pole spojů ovlivní obě sousední políčka
   najednou. Odpadá dotaz „co umí soused“ pro každý ze čtyř směrů.
4. **Žádná fronta při načítání předepsaných tvarů.** Každý z 5 784 známých tvarů nastaví
   4 spoje a každé nastavení vloží do fronty 2 políčka. To je asi 46 000 položek, které po
   úvodním průchodu přes všechna políčka už nic nového nepřinesou. Fronta se kvůli nim navíc
   dvakrát zvětšovala (19 600 → 39 000 → 78 000 položek). Teď se po každém předepsaném tvaru
   fronta vyprázdní, protože úvodní průchod zkontroluje všechna políčka tak jako tak.
5. **Hotové políčko se nevrací do fronty.** Když `propagate` doplní poslední neznámé spoje
   políčka, je to políčko rozhodnuté. `set` dostane jeho index (`done`) a do fronty ho
   nevloží, vloží jen souseda. Body 4 a 5 dohromady ubraly v obou částech asi 25 % času
   a přes 80 % paměti (viz DHAT).

### Zamítnuté pokusy

- **Fronta FIFO místo zásobníku (LIFO).** Políčka se zpracovávala v pořadí, v jakém přišla.
  Bylo to pomalejší: `part_one` 423 µs místo 356 µs (+19 %), `part_two` 486 µs místo 402 µs (+21 %).
  Zásobník zpracuje hned políčko, kterého se změna právě týkala, a dedukce se tak šíří
  „do hloubky“, dokud jsou data v cache. FIFO navíc nemůže frontu zmenšovat, takže drží
  všechna vložení najednou.

### Chybné a sporné vstupy

Všechny čtyři funkce (`part_one`, `part_two` i obě naivní) se chovají stejně:

- **sporný vstup** (například `-` u levého okraje) vrací `None`. Naivní dedukce to pozná
  podle prázdné množiny tvarů, hranová verze podle pokusu zapojit spoj, který už je
  nezapojený;
- **poškozený vstup** (prázdný, řádky různé délky, neznámý znak) spadne s popisem chyby
  (`panic!`). Kontrolu dělá jediná funkce `rows`, kterou volá naivní `parse` i `Board::new`,
  takže se pravidla nemohou rozejít.

### Testy

- `test_part_one`: všechny tři příklady ze zadání;
- `test_part_one_counts_only_deduced_tiles`: prázdná deska 4 × 4, kde jdou dovodit jen čtyři rohy;
- `test_contradictory_boards`: sporné desky vracejí `None` ve všech čtyřech funkcích;
- `test_ragged_board_panics`, `test_empty_board_panics`, `test_unknown_tile_panics`: poškozený vstup
  spadne se srozumitelnou zprávou;
- `test_part_one_matches_naive_on_generated_boards`: 210 desek, naivní a rychlá verze se musí
  shodovat. Desky vzniknou z vyřešených příkladů a ze 40 náhodných smyček (viz část 2), kde se
  0, 30, 60, 80 nebo 95 % tvarů schová za `.`.

### Výsledek

Na našem vstupu je známých 17 122 tvarů a čas tisku je `<answer>` (přijato na
adventofcode.com 9. 12. 2026). Nezávislé ověření: skript v Pythonu (`python3 -I`) se stejnou
dedukcí, ale napsaný jinak (množiny znaků, fronta), dal stejný výsledek na všech třech
příkladech i na vstupu.

## Část 2

**Úloha:** opravit *všechna* poškozená políčka tak, aby všechny cesty dohromady tvořily jedinou
uzavřenou smyčku přes všechna volná políčka. Pak spočítat čas tisku celé desky stejně jako
v části 1. V grafové terminologii hledáme hamiltonovskou kružnici v mřížce, ve které jsou
některá políčka předepsaná. Příklady: 662 985 pro první desku, 50 104 pro druhou (ta už
smyčkou je) a 2 663 193 pro třetí.

Obecně je hledání hamiltonovské kružnice NP-úplné. Zadání ale počítá s tím, že řešení jde
dovodit, a předepsaných tvarů je dost.

### Algoritmus 1: propagace + hledání s návratem (`part_two_naive`, `Loop`, `solutions`)

Stejné spoje a stejné pravidlo „stupeň 2“ jako v části 1, plus pravidlo proti menším smyčkám:

- Zapojené spoje tvoří vždy několik oddělených cest. Pro každý konec cesty si pamatujeme její
  druhý konec (pole `end`). Při zapojení spoje `u–v` se dvě cesty spojí v jednu a nové konce
  se navzájem zapíšou. To je O(1), bez union-find.
- Když jsou oba konce téže cesty sousedé, spoj mezi nimi by uzavřel menší smyčku. Je tedy
  nezapojený. Výjimkou je případ, kdy by tím vznikla smyčka přes úplně všechna políčka.
- Když zapojení spoje uzavře smyčku, která neobsahuje všechna políčka, je to spor.

Když propagace skončí a něco zůstane neznámé, vybere se neznámý spoj (přednostně na konci
cesty), zkusí se „zapojeno“ a při sporu „nezapojeno“. Stav se pro každou větev klonuje.
`solutions(input, 2)` hledá až dvě řešení, takže umí ověřit, že řešení je jediné.

**Na našem vstupu propagace sama zapojí všech 19 016 spojů smyčky a hledání se vůbec
nespustí.** Tuhle úlohu tedy rozhoduje pravidlo proti menším smyčkám.

### Algoritmus 2 (finální): `Board` s pravidlem jedné smyčky (`part_two`)

Je to tatáž struktura jako ve finální verzi části 1: plochá mřížka s rámečkem, spoje sousedních
políček se počítají sčítáním a fronta je zásobník. Navíc je zapnuté pole `end` (v části 1 zůstává
prázdné). Spoj mezi dvěma konci se zjistí z rozdílu indexů: `1` znamená vodorovný spoj,
`width` svislý. Hledání s návratem zůstalo jako záloha, jen jednodušší: bere první neznámý
spoj a vrací první nalezené řešení.

### Optimalizace a proč

| Krok | Čas `part_two` (benchmark) | Proč pomohl |
|---|---|---|
| naivní: `Vec<Vec<…>>`, `edge()` s dělením a `Option` (`part_two_naive`) | 915 µs | výchozí stav |
| plochá mřížka s rámečkem, spoje sčítáním (`part_two`) | 402 µs (2,3×) | méně větvení a žádné dělení v nejčastější operaci |
| bez zbytečné práce ve frontě (po `/simplify`, body 4–5 v části 1) | 313 µs (2,9×) | stejné jako v části 1 |

Naivní verze navíc nejdřív parsuje do masek tvarů z části 1 (`parse`) a teprve pak staví spoje.
Finální verze čte znaky rovnou. Zamítnutý pokus s frontou FIFO je popsaný v části 1.

### Nezávislé ověření výsledku

1. V Rustu `solutions(input, 2)` na skutečném vstupu našlo **právě jedno** řešení.
2. Skript v Pythonu (`python3 -I`) dostal vykreslenou smyčku (`Loop::render`) a ověřil:
   - překážky sedí;
   - předepsané tvary zůstaly;
   - každý spoj navazuje na souseda;
   - průchod po smyčce z prvního políčka se vrátí po 19 016 krocích, tedy přes všechna volná
     políčka.

   Pak nezávisle spočítal čas tisku `<answer>`.

### Testy

- `test_part_two`: tři příklady ze zadání;
- `test_part_two_examples_have_unique_loop`: příklady mají jediné řešení;
- `test_random_loops_are_valid`: generátor náhodných smyček dává desky s jediným řešením.
  Smyčka se staví z bloků 2 × 2 (každý je malá smyčka), které se slévají podél náhodné kostry
  (DFS). Sloučení dvou sousedních bloků přepne čtyři spoje (XOR masek);
- `test_part_two_matches_naive_on_generated_boards`: 210 desek, jako v části 1. Ze 210 desek
  jich 129 má jediné řešení (tam se verze musí shodovat přesně) a 83 vyžaduje hledání
  s návratem, takže je pokrytá i záložní větev;
- `test_part_two_rejects_impossible_boards`: spoj mimo desku, dvě oddělené smyčky a deska 3 × 3
  (lichý počet políček: šachovnicová mřížka nemá hamiltonovskou kružnici) vrací `None`.

### Výsledek

Na našem vstupu `<answer>` (přijato na adventofcode.com 9. 12. 2026).

## Benchmark a profilování

`cargo bench --bench day09` (Apple Silicon, release, skutečný vstup; v CI se místo něj použije
`data/examples/09-3.txt`). Konečné hodnoty po code review a `/simplify`, měřené postupně
v klidu:

| Funkce | Čas |
|---|---|
| `part_one_naive` | 3,57 ms |
| `part_one` | 268 µs (13×) |
| `part_two_naive` | 795 µs |
| `part_two` | 313 µs (2,5×) |

Naivní první část se oproti prvnímu měření (3,30 ms) zpomalila kvůli nové kontrole sporu
(prázdná množina tvarů) z code review. Naivní druhá část se zrychlila (915 → 795 µs), protože
spoje u překážek se teď nastavují jen jednou, z políčka překážky.

Zajímavost: naivní druhá část je rychlejší než naivní první. Fronta v ní je už od začátku,
kdežto naivní první část prochází mřížku 16× dokola.

DHAT (`cargo solve 9 --dhat`):

| Část | Celkem alokováno | Špička | Bloků |
|---|---|---|---|
| 1 (před `/simplify`) | 1,46 MB | 841 kB | 24 |
| 2 (před `/simplify`) | 1,62 MB | 1,00 MB | 25 |
| 1 | 230 kB | 226 kB | 10 |
| 2 | 391 kB | 387 kB | 11 |

Před `/simplify` tvořila špičku hlavně fronta: zbytečná vložení při načítání tvarů ji
dvakrát zvětšila. Teď se vejde do kapacity, kterou dostane na začátku (jedna položka na
políčko). Zbytek je fronta (8 bajtů na políčko), pole spojů (2 bajty na políčko), pole
`blocked` a v části 2 `end` (8 bajtů na políčko).

## Otevřené otázky

- Hledání s návratem se na skutečném vstupu nespustí. Kdyby jiný vstup vyžadoval hodně
  hádání, klonování celého stavu pro každou větev by bylo drahé. Pomohla by silnější
  pravidla, třeba paritní argument (šachovnicové obarvení) nebo hlídání oblastí odříznutých
  od zbytku.

## Code review a zjednodušení (9. 12. 2026)

**Code review** našel tyto problémy (opraveno):

- **Sporný vstup:** dával v naivní a rychlé verzi různé výsledky. Viz „Chybné a sporné vstupy“.
- **Řádky různé délky:** `Board::new` je tiše zapisoval přes okraj.
- **Spoje spodního okraje:** zůstávaly „neznámé“ a hledání s návratem by se na nich teoreticky
  mohlo větvit. Teď všechny spoje začínají jako nezapojené a neznámé jsou jen spoje mezi
  dvěma volnými políčky.
- **Benchmark:** porovnával části 2 bez ohledu na to, kolik má vstup řešení. Teď porovnává
  bezpodmínečně, protože oba vstupy, které benchmark používá (skutečný vstup i příklad 3),
  mají řešení jediné. Testy to ověřují.

**`/simplify`** (čtyři pohledy: znovupoužití, zjednodušení, efektivita, správná úroveň oprav):

- společná konstanta `DIRS` a funkce `weight` (poziční váha), `rows` (kontrola vstupu),
  `Loop::conn`, `Loop::ends` a `Loop::cell_edges`. `Loop::print_time` používá tabulku
  `COST_BY_CONN` místo hledání v `SHAPES`;
- `Board::set` místo `self.edges[e2] == UNKNOWN` testuje přímo to, o co jde: `e2 != e`
  (dvoupolíčková cesta, jejíž konce spojuje právě nastavený spoj). Část 1 se pozná podle
  `end: None` místo prázdného vektoru;
- generátor náhodných smyček v testech má jedno slití bloků místo dvou kopií;
- efektivita: body 4 a 5 v části 1. Zkoušel se i třetí návrh, číst řádky dvakrát místo
  ukládání pole `fixed`. Zrychlení bylo malé, kód se tím ale zjednodušil, takže zůstal.

**Zamítnuto při zjednodušování:**

- **`Loop::propagate` přes `cell_edges`:** iterátor `cell_edges` místo ručně rozepsané
  smyčky zpomalil naivní druhou část asi o 45 % (`Loop::new` 0,84 → 1,25 ms, ověřeno
  střídavým měřením a postupným vracením změn po jedné metodě). Funkce zůstala rozepsaná
  ručně a má o tom komentář.
- **`deduce_naive` s `checked_add_signed` a `grid.get`** místo souřadnic typu `isize`
  a kontroly mezí: kratší kód, ale o 5 % pomalejší (3,72 → 3,55 ms při návratu).
  Zůstala původní podoba.
