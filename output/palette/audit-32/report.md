# Confronto asset 1899 con la palette da 32 colori

Verifica del 13 dicembre 2026. Nessun asset del gioco modificato.

## Esito

Gli asset sono complessivamente coerenti con la palette calda e desaturata. Non emerge un asset con una combinazione cromatica completamente estranea. Il giallo del cursore di esame e il turchese medio degli oblo sono le differenze piu riconoscibili. La moneta contiene luci arancio pesca piu accese; il magnete un piccolo riflesso rosa.

| Asset | Osservazione visiva | Colori indicativi | Valutazione |
| --- | --- | --- | --- |
| `ui/cursors/cursor_magnifier_x2.png` | Giallo brillante e saturo, distinto dagli ocra e dagli ori spenti della palette | `#FFD110`, `#F4C80F` | Scostamento piu evidente. Puo essere intenzionale per rendere riconoscibile il cursore. |
| `ep01_cabin/oblo.png` | Turchesi medi piu intensi del freddo chiaro presente nella palette | `#407176`, `#5E898F`, `#37676C` | Famiglia coerente con acqua e vetro, ma la palette manca di questi toni intermedi. |
| `ui/coin.png` | Luci arancio pesca piu luminose e sature | `#FAAA78`, `#F7A674` | Differenza moderata; l'effetto rame rimane coerente con l'atmosfera. |
| `ep01_cabin/inventory_magnet.png` | Piccolo riflesso rosa salmone sul polo rosso | `#F28281` | Dettaglio marginale, circa il 2,1% della superficie visibile. |

Churchill e tutte le sue animazioni, mobili, parete attiva della cabina, letto, bottiglia, piuma, mappa, porta, lavabo, citofono, grafica del corridoio, logo e resto dell'interfaccia non richiedono segnalazioni per colori completamente fuori palette. Le variazioni locali restano compatibili con la tolleranza richiesta.

## Perimetro e metodo

- 65 file immagine presenti sotto `godot/assets/graphics`.
- 48 texture raggiungibili dai riferimenti di `project.godot`, scene e script.
- Inclusi i quattro pannelli del menu caricati dinamicamente con `panel_%s.png`, gli stati alternativi, tutte le immagini delle animazioni e gli oggetti di inventario.
- 17 immagini prive di riferimenti escluse, tra cui la cartella `_old`, `room.jpg`, `queen.png`, la prima versione della parete e alcuni cursori alternativi. Elenco in `excluded.txt`.
- Palette di riferimento: `../1899-32-from-reference/1899-32.hex`.
- Pixel completamente trasparenti esclusi; pixel semitrasparenti pesati per alpha.
- Confronto con il colore piu vicino attraverso CIEDE2000. Le distanze sono un supporto alla verifica visiva e non una definizione assoluta di compatibilita artistica.
- Tutte le texture hanno distanza massima inferiore a 20. Le quote sopra 15 sono circa 38,4% per il cursore giallo, 30,6% per l'oblo e 10,9% per la moneta. Queste quote misurano il distacco cromatico, non la percentuale di pixel da correggere.
- Letto, magnete con piuma e texture di grana contengono pochi pixel isolati sopra 15: non indicano una differenza cromatica rilevante nell'insieme.
- Misurati i colori dei file sorgenti. Nessuna prova del rendering nel gioco; modulazioni, luci, composizione alpha e visibilita delle singole situazioni non sono simulate.

## Risultati riproducibili

- `metrics.csv` e `metrics.json`: misure per tutte le 48 texture.
- `references.json`: file del progetto che referenziano ogni texture.
- `contact-1.png`, `contact-2.png`, `contact-3.png`: tavole di controllo visivo.
- `audit.ps1`: script di sola lettura sulle risorse Godot, con esportazione dei risultati in questa cartella e controllo numerico della formula CIEDE2000.
