# Den 11: Sprawling Warehouse

Řešení: [`src/bin/11.rs`](../src/bin/11.rs) · benchmark: [`benches/day11.rs`](../benches/day11.rs)

> Zadání ani vstup sem nekopírujeme (AoC to nepovoluje), jen vlastními slovy.

Postup „od dne 9“: vyřešit, projít příklady, nezávisle ověřit a odeslat. Optimalizace, testy,
review a tato dokumentace přišly až po přijetí. První hvězda byla přijatá kolem 6:04, druhá
v 6:47.

## Část 1

**Úloha:** program pro počítač s jediným registrem (akumulátorem). Instrukce jsou jen dvou druhů:
`acc = acc + X` a `acc = X − acc`. Každá může mít podmínku `if acc < Y` nebo `if acc > Y`
a provede se, jen když podmínka platí. Akumulátor začne na 2026 a program se projde jednou
shora dolů; výsledkem je konečná hodnota. Příklad ze zadání (12 instrukcí) dává 3545
(`data/examples/11.txt`).

Náš vstup má 185 instrukcí, z toho 93 s podmínkou a 73 typu `X − acc`. Čísla mají až
14 číslic, proto se počítá v `i128`. `i64` by na vstupu stačil, ale `i128` dává rezervu
i pro mezivýsledky ve druhé části.

### Algoritmus

Přímá simulace (`run`): O(n) pro n instrukcí.

### Optimalizace a proč

| Krok | `part_one` (benchmark) | Proč |
|---|---|---|
| `parse` přes `split_once` + `str::parse` (`part_one_naive`) | 9,1 µs | výchozí stav, z toho 8,9 µs parsování |
| ruční parser po bajtech (`parse_fast`), pevné části jen přeskakuje | 1,7 µs (−80 %) | viz níže |
| `parse_fast` kontroluje každou pevnou část (po code review a `/simplify`) | 1,97 µs (−78 %) | správnost: viz níže |

Simulace samotná trvá zlomek mikrosekundy, takže jediné, co jde zrychlit, je čtení vstupu.
Každý řádek má pevnou kostru (`acc = `, ` - acc`, `acc + `, ` if acc < `). `parse_fast` čísla
skládá po číslicích a pevné části zpočátku jen přeskakoval podle délky. Review ukázalo, že
pak tiše přečte `acc = acc - 5` jako `acc + 5` nebo `5 + acc` jako `5 - acc`. Teď každou
pevnou část ověří (`literal`) a na cokoli jiného spadne se zprávou, stejně jako přísný `parse`.

Kontrola nejdřív stála 55 % času (1,7 → 2,65 µs, ověřeno střídavým měřením staré a nové
verze). Příčinou bylo sestavení chybové zprávy přímo v `literal`, které bránilo vložení
funkce do smyčky. Po přesunu paniky do samostatné funkce s `#[cold]` a `#[inline(never)]`
zbylo +10 % (1,92 µs; bez kontroly vůbec 1,87 µs).

Přísný `parse` zůstává jako reference a test `test_parsers_agree` ověřuje na 500 náhodných
programech a na příkladu, že oba dávají stejné instrukce.

### Nezávislé ověření

Skript v Pythonu (regulární výraz na řádek, libovolně velká celá čísla) dal na příkladu 3545
a na vstupu stejné číslo.

### Výsledek

Na našem vstupu `<answer>` (přijato na adventofcode.com 11. 12. 2026).

## Část 2

**Úloha:** program je třeba použít obráceně. Hledáme, **kolik celých čísel** x (i záporných)
program převede na 2026. Příklad: 40 takových čísel, všechna mezi 412 a 507.

### Proč je odpověď vždy konečná

Instrukce rozdělí čísla nanejvýš na dvě poloosy (kde podmínka platí a kde ne). Na každé je
prostá: buď posun o X, nebo zrcadlení `X − acc`. Každá hodnota má tedy po jedné instrukci
nanejvýš 2 vzory a po n instrukcích nanejvýš 2ⁿ. Odpověď je proto vždy konečná, i když
může být obrovská. Naše je přes 10¹⁴, takže hrubá síla nepřipadá v úvahu.

### Algoritmus 1 (zamítnutý): dopředu po kusech (`pieces`, `count_preimages`)

Program je po částech afinní funkce. Na každém intervalu vstupů platí acc = ±x + c. Průchod
programem s množinou kusů (interval x, znaménko, posun) dělí kus podmínkou na dva a na konci
v každém kusu vyřeší ±x + c = 2026. Je to přesné, ale kusů může být až 2^(počet podmínek):
na vstupu s 93 podmínkami výpočet za 5 minut neskončil. Zůstal jen jako nezávislá kontrola
v testech na malých programech.

### Algoritmus 2: zpětně přes vzory intervalů (`part_two_naive`, `inputs_for`, `preimage`)

Jdeme od konce s množinou hodnot, ze kterých to má skončit v 2026. Na začátku je to jen {2026}.
Vzor intervalu při instrukci se skládá ze dvou částí:

- **tam, kde instrukce proběhne:** interval posunutý o −X (u `acc + X`) nebo zrcadlený
  `X − interval` (u `X − acc`), oříznutý na poloosu, kde podmínka platí;
- **tam, kde se přeskočí:** interval beze změny, ale jen jeho část mimo tu poloosu.

Podmínku reprezentuje typ `Guard` (`Always`, `Below(y)`, `Above(y)`). Jeho metoda `split`
rozdělí interval na část, kde instrukce proběhne, a část, kde se přeskočí. Protože místo, kde
instrukce proběhne, je poloosa, je každá část jediný interval. Simulace, zpětný výpočet
i dopředná verze po kusech tak čtou podmínku stejně. Zpětný výpočet navíc nepotřebuje žádnou
„nekonečnou“ hodnotu, protože intervaly vznikají z jediného bodu a zůstávají omezené.

Vzor intervalu je tak nanejvýš dva intervaly. Po každém kroku se seřadí a sloučí
překrývající se nebo sousedící intervaly (`normalise`). Odpovědí je součet délek. Konečný
seznam má **74 860 intervalů** a pokrývá čísla od −3,6 · 10¹³ do 1,05 · 10¹⁴. Zajímavé je, že
prvních 100 kroků od konce zůstává jediný interval; množina se rozpadá až v horní části
programu (546 intervalů po 150 krocích).

Složitost: O(n · m log m), kde m je počet intervalů (řazení v každém kroku).

### Nezávislé ověření

1. **Hrubá síla na příkladu:** všech 40 čísel v okně ±20 000 (412 až 507) leží v nalezených
   intervalech.
2. **Python:** vlastní zpětný výpočet (jiná reprezentace, celá čísla Pythonu, ∞ jako 10⁴⁰)
   dal stejných 74 860 intervalů a součet `<answer>`.
3. **Kontrola hranic dopředným během:** u každého z 74 860 intervalů dal program 2026 na
   obou krajích a 50 náhodných bodech uvnitř, a jinou hodnotu těsně za oběma kraji. Tím je
   ověřené, že intervaly nejsou ani příliš široké, ani usekané.

### Algoritmus 3 (finální): slévání místo řazení (`part_two`, `inputs_for_merge`)

Řazení v každém kroku je zbytečné:

- **posun o −X** zachová pořadí seřazeného seznamu, **zrcadlení** ho jen obrátí;
- **oříznutí na poloosu** vybere ze seřazeného seznamu souvislý úsek;
- **přeskočené části** zůstávají na svých místech.

Výsledek je tak sloučení dvou seřazených seznamů v jednom lineárním průchodu, rovnou
s uplatněním pravidla o sousedních intervalech. Dva buffery se mezi kroky střídají
(`std::mem::swap`) a pomocný buffer pro provedené části se znovu používá.

| Krok | `part_two` (benchmark) | Proč |
|---|---|---|
| zpětně s řazením (`part_two_naive`) | 4,1 ms | výchozí stav |
| slévání místo řazení + `parse_fast` (`part_two`) | 1,36 ms (−67 %) | O(n · m) místo O(n · m log m), méně alokací |
| + instrukce bez podmínky jen posunou nebo zrcadlí seznam, bez slévání; jedna přeskočená část na interval (`Guard::split`) | 0,97 ms (−76 %) | 92 ze 185 kroků nemá podmínku a posun i zrcadlení zachovají seznam disjunktní |

## Testy

- `test_part_one`, `test_part_two`: příklad ze zadání i ukázky z textu (11 → 8 → 85,
  podmínka 90 → 100), ve druhé části i hrubá síla na příkladu;
- `test_parsers_agree`: přísný a rychlý parser na 500 náhodných programech;
- `test_fast_parser_rejects_unknown_operator`, `test_fast_parser_rejects_missing_number`,
  `test_fast_parser_checks_fixed_parts`, `test_fast_parser_checks_the_mirror_form`,
  `test_strict_parser_rejects_unknown_operator`: chybný řádek skončí chybou se zprávou,
  nikdy tichým špatným výsledkem;
- `test_part_two_versions_agree_on_random_programs`: 1 000 náhodných programů s 1–12
  instrukcemi a malými čísly. Naivní a finální zpětná verze musí dát stejné intervaly,
  hrubá síla v okně ±400 musí přesně odpovídat členství v intervalech, dopředná verze po
  kusech musí dát stejný počet a počet nesmí překročit 2ⁿ;
- `test_preimage_bounds`: prázdný program (právě jedno řešení, 2026) a jedna podmíněná
  instrukce s jedním nebo dvěma vzory.

## Benchmark a profilování

`cargo bench --bench day11` (Apple Silicon, release, skutečný vstup):

| Funkce | Čas |
|---|---|
| `parse` | 8,5 µs |
| `parse_fast` | 1,8 µs |
| `part_one_naive` | 8,7 µs |
| `part_one` | 1,97 µs |
| `part_two_naive` | 4,05 ms |
| `part_two` | 0,97 ms |

Měřeno na silně vytíženém stroji (load average 14–25, souběžně běžely jiné úlohy).
Absolutní čísla proto kolísají až o desítky procent. Rozhodnutí se dělala střídavým
měřením obou verzí hned po sobě.

DHAT (`cargo solve 11 --dhat`):

| Část | Celkem alokováno | Špička | Bloků |
|---|---|---|---|
| 1 | 14,8 kB | 14,8 kB | 1 |
| 2 (před `/simplify`) | 25 MB | 12,6 MB | 50 |
| 2 | 21 MB | 10,5 MB | 49 |

První část alokuje jen vektor instrukcí. Ve druhé tvoří paměť tři vektory intervalů po 32
bajtech (`(i128, i128)`): současný, příští a provedené části, které při růstu na 74 860 položek
několikrát zdvojnásobí kapacitu.

## Code review a zjednodušení (11. 12. 2026)

- **Code review:**
  - rychlý parser teď na chybném vstupu padá stejně jako přísný (viz část 1);
  - oba parsery odmítnou jiný operátor než `<` a `>`;
  - u dopředné verze je v doc komentáři, že roste exponenciálně;
  - benchmark měří i `parse_fast`.
- **`/simplify`:**
  - typ `Guard` s metodou `split` místo `Option<(bool, i128)>`, kterou si každý algoritmus
    převáděl po svém;
  - `Instruction::apply` a `undo`;
  - společné `push_merged` pro naivní i slévací verzi a `count` i v naivní verzi;
  - `split` u kusů počítá práh přímo v souřadnicích x;
  - sentinel ∞ zůstal jen pro počáteční oblast dopředné verze.
- **Nepřevzato:**
  - **`i64` místo `i128`:** hodnoty ve vstupu jsou do 2⁴⁶ a mezivýsledky do zhruba 2⁵⁴,
    takže by `i64` stačil a slévání by bylo podle odhadu 1,3–1,8× rychlejší. Bezpečnost by
    ale stála na ručním odhadu mezí, proto zůstává `i128`;
  - **společný parser čísel:** podobné funkce mají dny 6 a 7, ale sdílená verze v `lib.rs`
    by zasáhla do hotových dnů;
  - **odložená afinní mapa** pro instrukce bez podmínky (posun i zrcadlení by se jen
    skládaly a aplikovaly až u další podmínky). Rychlá cesta bez slévání dala většinu
    zisku jednodušeji.

## Provozní poznámka

Push po první části visel přes HTTPS 16 minut (síť). Po ukončení a opakování s `timeout`
prošel hned. Push se od teď spouští s časovým limitem.
