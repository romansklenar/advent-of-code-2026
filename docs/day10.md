# Den 10: Icy Expanse

Řešení: [`src/bin/10.rs`](../src/bin/10.rs) · benchmark: [`benches/day10.rs`](../benches/day10.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

Postup „od dne 9“: vyřešit, projít příklady, nezávisle ověřit a odeslat. Optimalizace, testy,
review a tato dokumentace přišly až po přijetí. První hvězda byla přijatá v 6:02, druhá v 6:17.

## Část 1

**Úloha:** vstup tvoří několik oblastí oddělených prázdným řádkem. Každá oblast je mřížka
z chodeb (`.`), krystalů (`#`, neprůchozí), robotů (`@`) a úkrytů (`S`). Robotům se posílají
jednotlivé příkazy (nahoru, dolů, vlevo, vpravo). Hledáme nejmenší počet příkazů, po kterém
stojí každý robot ve vlastním úkrytu. Odpovědí je součin těchto minim přes všechny oblasti.
Příklad ze zadání má tři oblasti s minimy 28, 36 a 48, součin je 48 384
(`data/examples/10.txt`).

### Rozbor vstupu

Než jsem začal psát řešení, změřil jsem vstup skriptem v Pythonu. Oblastí je 5 a mají 4, 12,
5, 3 a 2 roboty. Bludiště v každé oblasti jsou **stromy**: počet průchodů mezi políčky je
přesně `políčka − komponenty`, takže nemají cykly. Každá souvislá část (komponenta)
obsahuje **přesně jednoho robota a jeden úkryt**. Roboti se tedy nemůžou potkat a minimum
oblasti je prostý součet vzdáleností robot → jeho úkryt.

### Algoritmus 1: BFS + přiřazení přes bitové masky (`part_one_naive`, `min_assignment`)

Řešení ale nespoléhá na „jeden robot na komponentu“:

1. z každého robota BFS po mřížce, odkud se vezmou vzdálenosti ke všem úkrytům
   (nedosažitelný úkryt má `u32::MAX`);
2. nejlevnější přiřazení robotů různým úkrytům spočítá dynamické programování přes masky
   obsazených úkrytů (`assign`). Robot `k` si vybírá úkryt, když je obsazeno `k` úkrytů.
   Složitost je O(2^S · S), kde S je počet úkrytů oblasti; pro 12 úkrytů je to 49 000 kroků.

Kolize robotů tento model ignoruje (je to dolní mez). Na vstupu je ale přesná, protože roboti
jsou v různých komponentách. Kdyby jich v jedné komponentě bylo víc, mohli by si v chodbách
stromu překážet a model by mohl vrátit příliš nízké číslo.

### Optimalizace a proč

| Krok | `part_one` (benchmark) | Proč |
|---|---|---|
| naivní (`part_one_naive`) | 22,6 µs | výchozí stav |
| přiřazení po komponentách + sdílený buffer BFS (`part_one`, `min_assignment_split`) | 19,0 µs (−17 %) | viz níže |
| po `/simplify`: jedna BFS (`bfs`), řádek nákladů bez pomocného vektoru, rychlejší parser | 17,9 µs | méně alokací |

- **Rozdělení podle komponent.** Roboti z různých komponent nikdy nesoupeří o stejný úkryt,
  takže DP stačí spustit pro každou komponentu zvlášť. Komponenta se pozná podle prvního
  dosažitelného úkrytu. Ve druhé oblasti (12 robotů) se tak 2¹² masek změní na 12 DP
  o jediném úkrytu.
- **Jeden buffer vzdáleností na oblast**, po každém BFS se vynuluje jen tam, kam se psalo.
  Fronta je `Vec` s indexem hlavy místo `VecDeque`.

Zbytek času tvoří parsování (5,3 µs po `/simplify`) a samotné BFS. Víc se tu dělat nevyplatí.

### Nezávislé ověření

Skript v Pythonu (`python3 -I`) postupuje jinak: najde komponenty, ověří, že každá má jednoho
robota a jeden úkryt, a sečte BFS vzdálenosti mezi nimi. Výsledek je stejný: 52, 108, 76, 132
a 684, součin `<answer>`.

### Výsledek

Na našem vstupu `<answer>` (přijato na adventofcode.com 10. 12. 2026).

## Část 2

**Úloha:** příkaz se teď vysílá **všem robotům oblasti najednou**. Kdo se může pohnout daným
směrem, pohne se; kdo narazí do zdi, zůstane stát. Hledá se nejkratší společná posloupnost
příkazů, po které stojí všichni roboti v úkrytech současně. Robot, který už v úkrytu je,
z něj dalším příkazem může zase odejít. Příklady: 21, 16 a 34.

Protože má každý robot vlastní komponentu, nikdy se nesrazí a stav oblasti je jen n-tice
pozic robotů. Každý robot je tedy deterministický automat nad abecedou {U, D, L, R}
a hledáme nejkratší slovo, které všechny automaty dovede do úkrytu. Obecně je to těžká
úloha (průnik automatů) a ani nemusí mít řešení. Dvě bludiště se nemusí dát nikdy
„srovnat“ a pak je odpovědí `None`.

### Model (`robots`, `Robot`)

Pro každého robota se políčka jeho komponenty očíslují lokálně v pořadí BFS, tedy podle
vzdálenosti od robota. Robot má číslo 0, takže počáteční stav jsou samé nuly. Předem se
spočítá tabulka přechodů `step[políčko * 4 + směr]` a seznam, která lokální políčka jsou
úkryty (komponenta jich může mít víc, počítá se nejbližší). Pozice robota se vejde do
`bits` bitů a celý stav se zabalí do jednoho `u128`.

Hranice modelu:

- **dva roboti v jedné komponentě:** mohli by si v chodbách překážet a to model neumí,
  takže `robots` skončí chybou se zprávou (`panic!`);
- **robot bez úkrytu:** je v pořádku, hledání pak vrátí `None`. `None` tedy znamená jen
  „řešení neexistuje“.

### Algoritmus 1: BFS přes společné stavy (`part_two_naive`, `broadcast_naive`)

Prohledávání do šířky po vrstvách s `FxHashSet` navštívených stavů. Cíl (všichni roboti
v úkrytu) se kontroluje už při vložení stavu. Je správné a jednoduché,
ale počet dosažitelných stavů roste exponenciálně s počtem robotů. Druhá oblast (12 robotů,
každý v bludišti o 17 políčkách, 17¹² ≈ 5,8 · 10¹⁴ možných stavů) zabrala **62 s**. Celkem
trval výpočet 63,5 s a odpověď `<answer>` byla správná.

### Nezávislé ověření před odesláním

Celou druhou oblast v Pythonu přímo spočítat nešlo, takže ověření mělo tři části:

1. **Oblasti 1, 3, 4 a 5:** vlastní BFS v Pythonu (jiná reprezentace: n-tice, číslování
   políček podle BFS) dal 27, 35, 72 a 469. Nalezené posloupnosti příkazů jsem odsimuloval
   přímo na mřížce a všechny končí s roboty v úkrytech.
2. **Dolní mez pro oblast 2:** minimum pro libovolnou podmnožinu robotů je dolní mezí pro
   celou oblast. Hladově jsem přidával vždy robota, který minimum podmnožiny zvedl nejvíc.
   Podmnožina 7 robotů už potřebuje 28 příkazů.
3. **Horní mez pro oblast 2:** prohledávání do hloubky s ořezáváním podle největší
   vzdálenosti do úkrytu našlo posloupnost `DDDDRRDDRUULLUURRRDRDDLLDDRR` (28 příkazů).
   Simulace na mřížce ji potvrdila.

Dolní i horní mez je 28, takže součin <redacted> = `<answer>` je ověřený.

### Algoritmus 2: IDA* (`broadcast_ida`, verze v commitu druhé části)

Ověřovací skript ukázal, že prohledávání do hloubky s dobrou dolní mezí je mnohem rychlejší
než BFS:

- **Dolní mez** je největší ze vzdáleností robotů do nejbližšího úkrytu. Jeden příkaz posune
  každého robota nejvýš o jedno políčko, takže mez nikdy nepřecení. Vzdálenosti se počítají
  zpětným BFS po grafu přechodů (`to_shelter`), protože tah je funkce políčko → políčko.
- **Limit délky** začíná na dolní mezi stavu, kde jsou všichni roboti na startu. Prohledávání
  do hloubky ořezává větve, kde mez překročí zbývající rozpočet. Když nic nenajde, zvětší
  limit o 1.
- **Paměť neúspěchů** `failed[stav]` drží největší rozpočet, se kterým stav selhal. Kdo
  selhal s rozpočtem b, selže i s menším.
- **Duplicitní roboti:** roboti se stejně tvarovaným bludištěm se pohybují identicky, takže
  se sleduje jen jeden z nich (`distinct`). Na našem vstupu žádní takoví nejsou, test
  `test_identical_mazes_count_once` to ověřuje na umělé oblasti.

S klíčem `Vec<u16>` to trvalo 0,78 s. Po zabalení stavu do `u128` (bez alokací a hashování
vektorů) 0,18 s. Slabinou je oblast 5: 2 roboti, cesta dlouhá 469 příkazů. IDA* opakuje
hledání pro každý limit od dolní meze až po 469 a zabere tam 163 ms. Navíc IDA* neumí
poznat, že řešení neexistuje: limit by zvyšoval donekonečna.

### Algoritmus 3 (finální): A* s frontou po košících (`part_two`, `broadcast_astar`)

A* se stejnou dolní mezí. Priorita f = g + h je malé celé číslo, takže místo haldy stačí pole
košíků `buckets[f]`. `best[stav]` drží nejkratší známou cestu do stavu. Když stav zabere nejvýš 22 bitů
(oblasti 1, 4 a 5), je `best` obyčejné pole o 2²² položkách (16 MB) indexované přímo
stavem; jinak je to `FxHashMap`. Mez je *konzistentní*:
jeden tah ji změní nejvýš o 1. Proto je první vyzvednutý cílový stav optimální a žádný stav
se nemusí zpracovat znovu. Na rozdíl od IDA* se nic neopakuje a A* skončí i na neřešitelné
oblasti, protože stavů je konečně mnoho.

### Optimalizace a proč (měřeno po oblastech, release)

| Oblast (roboti × políčka) | BFS (naivní) | IDA* `Vec` | IDA* `u128` | hustý BFS | **A*** |
|---|---|---|---|---|---|
| 1 (4 × 31) | 41 ms | 2,3 ms | 1,6 ms | 18,8 ms | 1,6 ms |
| 2 (12 × 17) | 62 s | 19,4 ms | 12,7 ms | – (17¹² stavů) | 20,6 ms |
| 3 (5 × 31) | 334 ms | 5,7 ms | 2,8 ms | 101 ms | 2,9 ms |
| 4 (3 × 127) | 77 ms | 17,9 ms | 2,1 ms | 26,3 ms | 2,6 ms |
| 5 (2 × 1151) | 58 ms | 723 ms | 163 ms | 17,9 ms | 16,5 ms |
| **celkem** | **63,5 s** | **0,78 s** | **0,18 s** | – | **44 ms** |

Úpravy A* po `/simplify` (benchmark, celá druhá část):

| Krok | `part_two` |
|---|---|
| A* s `FxHashMap` (stav před `/simplify`) | 19,2 ms |
| + pole místo hash mapy pro stavy do 22 bitů, cíl poznaný z `g == f`, krok a mez v jednom průchodu, `entry` místo `get` + `insert` | **12,5 ms** (−35 %) |

Skoro celé zrychlení dává pole místo hash mapy. Oblast 5 má přes 140 000 stavů a A* jich
většinu jen vloží a porovná, takže hashování tam bylo nejdražší operací. Ostatní tři úpravy
dohromady ubraly asi 8 % a každá zvlášť by se ztratila v šumu.

V benchmarku (zahřátý stroj, bez spuštění procesu) trvá `part_two` 19,2 ms. Naivní BFS
benchmark srovnává jen na příkladu (1,43 ms proti 0,11 ms), protože na skutečném vstupu by
jedno měření trvalo minutu.

### Zamítnuté pokusy

- **Hustý BFS** (stav jako číslo ve smíšené soustavě, navštívené stavy v bitmapě místo
  hash setu). Vyhrál jen v oblasti 5, kde je stavový prostor malý (1 151² = 1,3 mil.)
  a cesta dlouhá. Jinde prohledává zbytečně moc stavů a na oblast 2 se nevejde do paměti.
  Kombinace hustého BFS a IDA* by dala asi 37 ms, ale vyžadovala by dva algoritmy a ručně
  nastavenou hranici mezi nimi. A* je s 44 ms stejně dobrý jednou metodou.
- **IDA* jako finální řešení:** je o něco rychlejší na oblasti 2 (12,7 proti 20,6 ms), ale
  pomalý na dlouhé cestě (oblast 5) a nekončí na neřešitelném vstupu.
- **Klíče `u64` místo `u128`:** stav se vejde do 60 bitů, ale s naší `FxHasher` byla hash
  mapa pomalejší (27,2 proti 19,8 ms). `finish` vrací jen součin, takže nižší bity hashe
  závisí jen na nižších bitech klíče a roboti zabalení ve vyšších bitech se shlukují.
  Hashování `u128` (dvě kola) míchá lépe. Lepší `finish` by ovlivnil i dny 1, 5, 6 a 7,
  proto jsme ho neměnili.
- **IDA* skončí i bez řešení:** ponecháno beze změny, protože je to odeslaná verze, která
  slouží jen ke srovnání. Testy ji volají jen na řešitelných oblastech.

### Chyba nalezená testy

Generované testy odhalily, že `robots` číslovaly políčka v pořadí mřížky, ne podle vzdálenosti
od robota, a přitom předpokládaly, že robot má lokální číslo 0. Na příkladech i na skutečném
vstupu stojí každý robot v levém horním políčku své komponenty, takže to náhodou sedělo
a odeslaná odpověď je správná. Obecně by ale hledání startovalo jinde, než robot stojí.
Teď se políčka řadí podle vzdálenosti od robota.

### Výsledek

Na našem vstupu `<answer>` (přijato na adventofcode.com 10. 12. 2026).

## Testy

- `test_part_one`, `test_part_two`: příklady ze zadání pro naivní a rychlou verzi
  a v části 2 pro každou oblast i IDA* a A*;
- `test_part_one_split_matches_naive`: 300 náhodných vstupů, v nichž mají komponenty 1–3
  roboty, takže se testuje i DP s více roboty v jedné komponentě;
- `test_part_two_versions_agree`: 200 náhodných vstupů s jedním robotem na komponentu.
  Ze 404 oblastí je 292 řešitelných a 112 neřešitelných a 297 má aspoň dva roboty. A* se
  musí shodnout s BFS i na `None`; IDA* se volá jen u řešitelných oblastí;
- `test_identical_mazes_count_once`: tři stejná bludiště vedle sebe se sledují jako jeden robot;
- `test_shared_component_is_not_supported_in_part_two`: dva roboti v jedné komponentě
  ukončí část 2 chybou; `test_part_one_ignores_collisions_in_a_shared_component`: část 1
  pro ně spočítá přiřazení podle vzdáleností;
- `test_several_shelters_and_none`: robot se dvěma úkryty jde k bližšímu, robot bez úkrytu
  vrací `None` ve všech verzích;
- `test_crlf_and_robotless_regions`: konce řádků `\r\n` nevadí. Oblast bez robotů potřebuje
  0 příkazů, takže součin je 0 (doslovný význam zadání);
- `test_open_border_panics`, `test_ragged_region_panics`: oblast musí být obdélník obehnaný
  `#`, protože BFS počítá sousedy aritmetikou indexů.

Náhodná bludiště vznikají náhodným DFS po místnostech (dokonalé bludiště = strom), několik
jich stojí vedle sebe se společnou zdí. Generátor je deterministický (`XorShift`).

## Benchmark a profilování

`cargo bench --bench day10` (Apple Silicon, release, skutečný vstup):

| Funkce | Čas |
|---|---|
| `parse` | 6,4 µs |
| `part_one_naive` | 22,6 µs |
| `part_one` | 19,0 µs |
| `part_two` | 12,5 ms |
| `part_two_ida` (odeslaná verze) | 197 ms |
| `part_two_naive` (jen příklad) | 1,36 ms |
| `part_two` (příklad) | 92 µs |

(Konečné hodnoty po `/simplify`: `parse` 5,3 µs, `part_one_naive` 21,8 µs, `part_one` 17,9 µs.)

DHAT (`cargo solve 10 --dhat`):

| Část | Celkem alokováno | Špička | Bloků |
|---|---|---|---|
| 1 | 77 kB | 44 kB | 147 |
| 2 (s `FxHashMap`) | 52 MB | 17 MB | 4 981 |
| 2 (pole pro malé stavy) | 61 MB | 21,6 MB | 4 831 |

Ve druhé části tvoří paměť hlavně tabulka `best` a košíky stavů. Pole pro stavy do 22 bitů
má až 16 MB (4 bajty × 2²²) a vytváří se znovu pro každou oblast, proto celková alokace
vzrostla. Za 35 % času to stojí za to. Pole typu `u16` (odpovědi jsou pod 65 535) by paměť
snížilo na polovinu při stejné rychlosti.

## Zjednodušení (10. 12. 2026)

Code review a `/simplify` (čtyři pohledy) přinesly kromě úprav A* popsaných výše:

- **Jedna BFS (`bfs`)** pro naivní vzdálenosti, rozdělené přiřazení i model části 2. BFS
  vrací i pořadí navštívených políček, takže `robots` nemusí políčka třídit podle vzdálenosti.
- **Společná funkce `neighbours`** pro čtyři sousedy. Pořadí směrů (nahoru, dolů, vlevo,
  vpravo) je tak zapsané na jednom místě. Funkce vrací pole, ne iterátor, protože ve dni 9
  iterátor zpomalil řešič o 45 %.
- **Společné obaly a výpočty:** `solve_two` pro všechny tři varianty části 2 a `offsets`
  (rozložení bitů) pro naivní BFS i A*.
- **Hranice modelu na jednom místě:** sdílená komponenta skončí v `robots` chybou a `None`
  znamená jen „nemá řešení“. Parser oblasti bez robotů nezahazuje.
- **Pevné okraje vstupu:** parser hlídá obdélník obehnaný `#` a konce řádků `\r\n`. Převod
  lokálních čísel políček do `u16` je kontrolovaný a DP přes masky odmítne víc než 24 úkrytů.

## Otevřené otázky

- Kdyby bylo víc robotů v jedné komponentě, část 1 počítá přiřazení podle vzdáleností
  (kolize ignoruje) a část 2 skončí chybou. Na takové vstupy by bylo potřeba hledat přes
  skutečné pozice s kolizemi.
