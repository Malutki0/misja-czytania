# Misja Czytaj

Aplikacja na Maca, która pomaga skończyć książkę w wyznaczonym czasie. Domyślnie misja trwa 7 dni. Program dzieli pozostałe strony na dni i codziennie liczy nowy cel. Dni wolne pomija, a na weekend można ustawić większy albo mniejszy cel.

Ekran „Dziś” ma diagram nawyków z książki „Atomowe nawyki” Jamesa Cleara: łańcuch kratek z ostatnich pięciu tygodni i iks za każdy dzień z misją na 100%. Po przerwie aplikacja przypomina, żeby nie opuszczać dwóch dni z rzędu. W ustawieniach wpisujesz, po czym czytasz, np. „Po kolacji”, i ta formuła stoi przy łańcuchu.

Jest też stoper, notatki, odznaki, statystyki i grafika z podsumowaniem roku. Książkę można dodać po numerze ISBN. Wpisujesz go ręcznie, skanujesz kamerą albo odczytujesz ze zdjęcia kodu.

<img src="zrzuty/rok.png" alt="Grafika z podsumowaniem roku na przykładowych danych" width="280">

Podsumowanie roku na przykładowych danych.

## Uruchomienie

Potrzebny jest Mac z procesorem Apple, macOS 15 i Command Line Tools. Pełny Xcode nie jest potrzebny.

```bash
./zbuduj.sh
open "build/Misja Czytaj.app"
```

Skrypt podpisuje aplikację lokalnie (ad hoc). Taka wersja jest do uruchomienia na swoim Macu.

## Dane

Książki i wpisy są w pliku `dane.json` w folderze „Misja czytania” na iCloud Drive. Bez iCloud aplikacja zapisuje je w `~/Library/Application Support/Misja czytania`. Przy pierwszym uruchomieniu zobaczysz trzy przykładowe książki. Liczby stron też są przykładowe.

Raz dziennie, przed pierwszą zmianą, aplikacja zapisuje kopię `dane.json`. Trzyma 14 ostatnich w `~/Library/Application Support/Misja czytania/Kopie`, czyli poza iCloud. Okładek w kopiach nie ma. Jeśli pliku z danymi nie da się odczytać, aplikacja go nie nadpisze. Pokaże błąd i pozwoli przywrócić kopię.

Dane książek i okładki aplikacja pobiera z Biblioteki Narodowej, Open Library i Apple Books. Wysyła do nich ISBN albo tytuł i autora.

## Import z CSV

W ustawieniach można dodać książki z pliku wyeksportowanego z Goodreads albo z własnego arkusza CSV. W arkuszu wymagana jest tylko kolumna `Tytuł`. Aplikacja rozpoznaje też kolumny `Autor`, `Strony`, `ISBN`, `Ocena`, `Data przeczytania`, `Data dodania`, `Status`, `Tagi`, `Recenzja` i `Format`.

* Kolumny mogą być oddzielone przecinkami, średnikami albo tabulatorami.
* Książka jest pomijana, jeśli w bibliotece jest już ten sam ISBN albo tytuł i autor.
* Czytane książki trafiają do kolejki, a te do przeczytania na listę życzeń.
* W arkuszu z ocenami od 1 do 10 aplikacja zamienia je na skalę od 1 do 5. Rozpoznaje ją po ocenie wyższej niż 5. Jeśli takiej nie ma, zostawia oceny bez zmian.

## Kod

| Plik | Co w nim jest |
| --- | --- |
| `Model.swift` | dane, zapis i obliczanie misji |
| `Dzis.swift` | ekran z misją na dziś |
| `Biblioteka.swift` | półka, notatki i dodawanie książek |
| `Statystyki.swift` | kalendarz i wykresy |
| `Rok.swift` | podsumowanie roku i grafika |
| `Import.swift` | odczyt CSV i import książek |
| `Kopie.swift` | kopie automatyczne i przywracanie |
| `Uslugi.swift` | ISBN, okładki, kamera i powiadomienia |
| `Wyglad.swift` | kolory i wspólne elementy |
| `Aplikacja.swift` | okna, ustawienia i pasek menu |

Makra `@State` nie ma, bo projekt kompiluje się samym `swiftc`. Stan widoków trzymam w klasach `ObservableObject`.

## Wersja na telefon

Folder `web/` to ta sama misja jako aplikacja ze strony (PWA), bez App Store. Na iPhonie: Safari, Udostępnij, „Do ekranu początkowego”. Działa bez internetu, a dane zostają na telefonie. Plik kopii ma ten sam format co `dane.json` z Maca, więc można go wczytać w obie strony.

Czysty HTML, CSS i JavaScript, bez instalowania pakietów. Podgląd na komputerze:

```bash
node narzedzia/serwer.mjs
```

Adres: https://malutki0.github.io/misja-czytania/ (gałąź `gh-pages`). Aktualizacja po zmianach w `web/`: podnieś `WERSJA` w `sw.js`, commit, potem:

```bash
git push origin $(git subtree split --prefix web):refs/heads/gh-pages --force
```

Czego nie ma względem Maca: widżetu, powiadomień i automatycznej synchronizacji.
