# Co jsme se naučili (AoC 2026, dny 1–9)

Shrnutí poznatků z prvních devíti dnů: jak řešit, ověřovat a optimalizovat úlohy v Rustu
a jak s tím pracuje AI agent. Podrobnosti s měřeními jsou v `docs/dayNN.md`. Tady jsou
jen obecné závěry a odkazy na dny, kde se ukázaly.

## 1. Správnost má přednost před rychlostí

- **Ze zadání se jen dá odhadnout, co bude ve vstupu.** Ve dni 7 se ve vstupu opakovalo
  192 jmen, přestože zadání působilo, že jsou jedinečná. Parser, který duplicity odmítal,
  vrátil `None`. Proto se před odesláním vždy pouští skutečný vstup a výsledek se nezávisle ověřuje.
- **Nezávislé ověření musí být opravdu nezávislé.** Osvědčily se tyto tři podoby:
  - jiný algoritmus (naivní verze);
  - jiný jazyk a jiná formulace, například Python s přesnými zlomky (den 7) nebo
    proměnné na hranách místo na políčkách (den 9);
  - u hledacích úloh **kontrola samotného řešení**, nejen čísla. Ve dni 9 Python prošel
    celou smyčku a ověřil, že je jediná a obsahuje všechna políčka. Rust navíc ověřil,
    že jiné řešení neexistuje.
- **Naivní verze zůstává jako reference.** Testy a benchmarky ověřují `naive == optimised`
  a od 8. 12. to dělá i CI (`cargo test --benches`). Díky tomu může optimalizace být
  odvážná, protože regrese se hned projeví.
- **`tests/answers.rs` hlídá přijaté odpovědi.** Refaktoring, `/simplify` ani code review
  nemůžou tiše změnit odpověď na skutečném vstupu.
- **Generované vstupy najdou víc chyb než příklady ze zadání.** Nejlépe se generují
  *vyřešené* instance, ze kterých se pak část informace schová. Ve dni 9 vznikla náhodná
  smyčka z kostry stromu nad bloky 2 × 2 a desky s 0–95 % schovaných políček pokryly
  i větev hledání s návratem (83 z 210 desek). Náhodné vstupy jsou deterministické
  (`XorShift` s pevným seedem), takže každá chyba jde zopakovat.
- **Code review hledá jiné chyby než testy.** Typicky jde o to, jak se naivní a rychlá
  verze chovají na nesmyslném vstupu (den 9: sporná deska vracela `Some` a `None`), nebo
  o přetečení (dny 5 a 7). Pravidlo z dne 9: poškozený vstup spadne se zprávou (`panic!`),
  `None` znamená jen „řešení neexistuje“, a kontrola vstupu je v jedné funkci, kterou
  sdílejí všechny verze.

## 2. Optimalizace: měřit, ne hádat

- **Největší zrychlení přináší jiný pohled na úlohu.** Mikrooptimalizace přidají mnohem
  méně. Příklady:
  - den 8: zpětné mapování pozice místo stavění řetězce;
  - den 7: šíření řízené závislostmi;
  - den 9: zjištění, že zužování tvarů je totéž co pravidlo „stupeň 2“ na hranách. Jeden
    řešič pak zvládl obě části a byl 13× rychlejší.
- **Intuice o rychlosti se často mýlí.** Pomalejší byly:
  - přísnější parser (den 1);
  - parser po bajtech místo `lines()` (den 3);
  - hardwarová odmocnina přes `f64` s opravou (den 8);
  - fronta FIFO místo zásobníku (den 9, +20 %).

  Každý pokus proto jde do dokumentace i s čísly, zamítnuté také.
- **Porovnávat jen ve stejném buildu a na klidném stroji.** Ve dni 4 vypadal jeden krok
  jako zlepšení, ale ve stejném buildu se ukázal jako zhoršení. Když běží souběžní agenti,
  je měření zašuměné, a všechno se proto potom přeměřilo postupně
  („Sekvenční přeměření“ ve dnech 1–8).
- **Criterion porovnává s posledním uloženým během, ne s „originálem“.** Ve dni 9 hlásil
  −37 %, protože posledním během byl zamítnutý pokus s FIFO. Pro poctivé porovnání:
  `cargo bench --bench dayNN -- --save-baseline pred` a potom `-- --baseline pred`.
- **Počítat práci, nejen čas.** Ve dni 9 ukázalo počítadlo 180 000 vyzvednutí z fronty
  na 19 000 políček. Většina byla zbytečná práce z načítání vstupu. Dvě malé změny
  (vyprázdnit frontu, nevracet do ní hotové políčko) ubraly 25 % času a 80 % paměti.
- **DHAT odhalí, co benchmark nevidí:** opakované zvětšování vektorů a zbytečné alokace.
  Ve dni 9 klesla špička paměti z 1 MB na 0,39 MB.
- **Abstrakce v Rustu nejsou vždy zadarmo.** Ve dni 9 zpomalilo nahrazení ručně
  rozepsané smyčky iterátorem (`cell_edges`) naivní řešič o 45 %. Zjistilo se to jen
  díky tomu, že se po refaktoringu přeměřovalo. Příčinu ukázalo postupné vracení změn
  po jednotlivých metodách (bisekce).
- **„Zjednodušení“ je také změna výkonu.** Po `/simplify` je nutné pustit benchmarky
  a u každé zhoršující změny se rozhodnout, jestli za to čitelnost stojí.

## 3. Postup a soutěž

- **Na žebříčku rozhoduje čas odeslání, ne rychlost kódu.** Od dne 9 platí pořadí:
  vyřešit → projít příklady → nezávisle ověřit → odeslat → teprve potom optimalizovat,
  testovat a dokumentovat. Den 9 měl obě hvězdy za 3 minuty po zveřejnění (6:00–6:03),
  zbytek práce přišel potom.
- **Nejdřív přímočaré a správné řešení.** První verze dne 9 (propagace + hledání
  s návratem, bez optimalizací) běžela pod 16 ms. Optimalizovat před odesláním by jen
  zdrželo.
- **Plán A pro těžké úlohy:** propagace omezení, a až když nestačí, hledání s návratem.
  Ve dni 9 se hledání vůbec nespustilo, ale připravené bylo a testy ho pokrývají.

## 4. Práce s agenty a nástroji

- **Paralelní subagenti (jeden na den nebo část) zrychlí práci, ale potřebují pravidla:**
  - vlastní `CARGO_TARGET_DIR`;
  - žádné `cargo fmt` přes celý projekt (formátovat jen vlastní soubory přes `rustfmt`);
  - žádný git;
  - `[[bench]]` přidat až ve chvíli, kdy soubor benchmarku existuje (jinak se rozbije
    každý příkaz `cargo`).
- **Review a `/simplify` jako čtyři nezávislé pohledy** (znovupoužití, zjednodušení,
  efektivita, správná úroveň oprav) najdou víc než jeden obecný. Nálezy je ale potřeba
  vyhodnotit a přeměřit, nepřebírat je slepě.
- **Kontrola před commitem musí commit opravdu zastavit.** Ve dni 9 šel commit ven
  s varováními clippy, protože `cargo clippy | grep …` končí úspěchem i při varováních.
  Správně: `cargo clippy --all-targets -- -D warnings && git commit …`.
- **Commity po částech jdou rozdělit i zpětně**, když se stav po první části uloží jako
  snímek. Každý commit se pak ověří ve vlastním `git worktree` (build, clippy, testy
  se skutečnými vstupy). Pozor na `git filter-branch --all`: přepíše i zálohy a `origin/main`.
- **Sandbox:** aoc-cli, `git push` a `gh` musí běžet mimo sandbox (proxy rozbíjí TLS).
  Bezpečnostní hook blokuje příkazy, ve kterých vidí holé `set`, i uvnitř heredocu.
  Delší skripty je proto lepší uložit do souboru.
- **Plánované spuštění (cron v sezení) funguje, jen když sezení běží a Mac nespí.**
  Ráno 9. 12. to vyšlo.

## 5. Bezpečnost a pravidla AoC

- Vstupy, stažená zadání a `data/answers.txt` jsou v `.gitignore` a nikdy nebyly
  v historii gitu. Session cookie leží mimo repo (`~/.adventofcode.session`, `chmod 600`)
  a nikdy se nevypisuje.
- Dokumentace popisuje úlohy vlastními slovy. Příklady ze zadání v `data/examples/` jsou
  šedá zóna: u soukromého repa nevadí, před zveřejněním je zvažte. Hotová řešení je
  lepší zveřejnit až po skončení soutěže (po 12. 12., případně po vyhodnocení 3. 1. 2027).
