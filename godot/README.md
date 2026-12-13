# 1899 — Steam & Spirit · Episodio 1

Progetto per **Godot 4.7.2 standard / GDScript**, renderer Compatibility.
Non richiede .NET, Docker o un server web. L'edizione in `../_MATERIALE/exe_EP1/1899` resta il riferimento per il porting.

## Avvio

1. Avvia `C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe`.
2. Importa `project.godot` in questa cartella.
3. Premi **F5 nell'editor** per avviare il gioco.

```powershell
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe' --editor --path 'C:\htdocs\_OLD\_GAMES\1899\godot'
```

## Cosa è giocabile

- Cabina con grafica e animazioni originali.
- Esame, raccolta di Bourbon, penna e calamita, combinazione della penna magnetica.
- Enigma del lavandino, recupero della chiave e apertura della porta.
- Apertura con quattro battute e posa seduta; versamento del Bourbon in tre battute e uscita dopo la battuta sulla porta, con posa di spalle.
- Corridoio con scorrimento e ritorno alla cabina, conservando i progressi.
- Conversazione dell'interfono in battute successive, con Churchill e Kelvin distinti.
- Inventario scorrevole con esame, selezione e combinazione tramite mouse.
- Un salvataggio manuale locale e menu con istruzioni, caricamento e nuova partita.
- Raccolta opzionale dei penny: il primo si trova aprendo il comò con la chiave
  della cabina. Moneta e contatore restano accanto alla bussola, senza tooltip.
  Gli altri due ritrovamenti di EP01 devono ancora essere definiti.
  L'icona della raccolta è configurabile per episodio tramite `definition.secret_icon`.

Il corridoio superiore collega cabina, camerata, ponte di comando e corridoio inferiore.
Dalla camerata si raggiungono il bagno e lo studio di Kelvin. Sul ponte inferiore
si trovano il laboratorio di Cook e la cucina. La consegna dell'equipaggiamento
completo avvia l'immersione e la schermata di fine episodio.

La lingua predefinita è l'italiano; il pulsante Lingua nel pannello aiuti alterna italiano e inglese.
Le stanze vengono caricate in modo **sincrono**.

## Schermo e mobile landscape

La base logica è **1280 × 720 (16:9)**, definita in `project.godot`.
Lo stretch `canvas_items`, con proporzioni `keep` e scala `fractional`, ingrandisce
o riduce il gioco fino a occupare lo spazio disponibile senza deformarlo.
Gli schermi di proporzioni diverse mostrano bande simmetriche; la pixel art può
avere pixel di ampiezza non uniforme con scale frazionarie.
L'orientamento mobile è landscape. La UI ricava la larghezza dalla base del progetto;
le stanze conservano scala e coordinate, con centraggio o scorrimento già esistenti.
Leggibilità, tocchi e aree sicure di notch e fotocamere richiedono una prova su device reale.

## Comandi

Il gioco usa il **mouse**; tastiera e controller non interagiscono con il mondo.

| Azione | Comando |
| --- | --- |
| Camminare | Clic sinistro sul pavimento |
| Aprire le scelte | Clic sinistro su un oggetto, persona o uscita |
| Esaminare | Lente nel pannello oppure tasto destro sull'oggetto |
| Interagire | Mano, bocca o porta nel pannello |
| Selezionare un oggetto | Combina nel pannello dell'inventario |
| Usare l'oggetto selezionato | Clic sul bersaglio nella stanza |
| Combinare | Seleziona il primo oggetto con Combina e clicca sul secondo |
| Annullare la selezione | Clic sul pavimento |
| Pausa, salva, carica, lingua, musica | Bussola |
| Indizi hotspot | Pulsante nel pannello della bussola |
| Avanzare una sequenza | Clic sinistro; durante cammini, attese e animazioni bloccanti i clic sono ignorati |
| Confermare una presentazione | Pulsante Continua |

**F5 avvia dall'editor; F5/F9 non sono scorciatoie del gioco.**
Gli indizi spariscono alla prossima interazione. Il menu sospende sequenze, animazioni ed eventi ambientali della stanza. Salva, Carica e Ricomincia restano disabilitati durante le sequenze.

## Struttura

| Componente | Responsabilità |
| --- | --- |
| `scripts/main.gd` | Collega i componenti, inoltra input e conserva la selezione temporanea |
| `scripts/game_ui.gd` | Controlli, inventario scorrevole, speaker, dialoghi e menu; emette segnali |
| `scripts/game_state.gd` | Inventario, raccolte definitive e progressi per ambito; nessun accesso al disco |
| `scripts/save_store.gd` | Salvataggi versione 4, con episodio, ID univoci e validazione |
| `scripts/data/secret_catalog.gd`, `scripts/achievement_store.gd` | Scoperte opzionali per episodio e achievement locali permanenti |
| `scripts/world/room_manager.gd` | Sostituzione delle stanze, personaggi, centratura/scorrimento e pausa delle animazioni |
| `scripts/world/room.gd` | Cache degli hotspot, inoltro delle azioni e sincronizzazione dello stato |
| `scripts/world/character.gd` | Movimento e animazioni riutilizzabili per Churchill e altri personaggi |
| `scripts/actions/interaction_controller.gd` | Richiesta di avvicinamento e rivalutazione del bersaglio all'arrivo |
| `scripts/actions/sequence_runner.gd` | Esecuzione ordinata dei passi e attese di conferma/completamento |
| `scripts/hotspots/` | Interfaccia comune e comportamenti condivisi: raccolta, uscita e interazione con personaggi |
| `scenes/rooms/epNN_<stanza>.tscn` | Fondale, oggetti, animazioni, interazioni base e definizioni inventario incorporate |
| `scenes/rooms/epNN_<stanza>.gd` | Azioni narrative, conversazioni e aggiornamenti visivi della stanza |
| `scenes/episodes/epNN/` | Scena e script dell'episodio, con configurazione incorporata |
| `scripts/data/` | Tipi di risorsa, cataloghi e schema dei progressi |
| `assets/dictionaries/common/`, `assets/dictionaries/epNN/` | Vocabolario comune (UI inclusa) e testi IT/EN degli episodi |
| `scripts/data/world_catalog.gd` | Registro delle stanze e degli episodi disponibili |
| `scenes/characters/churchill.tscn` | Personaggio giocante riutilizzabile con animazioni già configurate |

I componenti ricevono stato e dipendenze esplicitamente, senza singleton.
Le API usano snake_case: `get_status()` legge, `set_status()` modifica subito e
`change_status()` prepara un effetto da eseguire nella sequenza.
Le risorse descrivono i contenuti e restano condivise; le mutazioni della partita
appartengono a `GameState`. Nessun nodo della stanza viene scritto nel salvataggio.

## Creare e modificare le stanze

La [Guida alle stanze](GUIDA-STANZE.md) descrive il procedimento da seguire:
analisi dell'originale, scena e script, hotspot, inventario, combinazioni,
testi, progressi, varianti grafiche, sequenze e verifiche.
Le istruzioni per chi interviene sul progetto sono in [AGENTS.md](AGENTS.md).

## Salvataggi

Il percorso è `user://game_save.json`, normalmente sotto
`%APPDATA%\Godot\app_userdata\1899 — Steam & Spirit\` su Windows.
Il gioco non carica automaticamente. Ricomincia azzera la partita corrente e conserva il file.

Il campo `secrets` conserva gli ID dei penny trovati nella partita:
il contatore si ripristina caricando e torna a zero ricominciando.
Il primo penny si ottiene durante l'apertura del comò con la chiave.
Il penny non occupa l'inventario utilizzabile.
Completare la raccolta sblocca un achievement interno al gioco, conservato in
`user://achievements.json` anche dopo una nuova partita o un caricamento precedente.
Il nome attuale del traguardo EP01 è «Spiccioli di bordo».

Il formato versione 4 contiene episodio, inventario, raccolte, progressi, scoperte, stanza e posizione. Sono stati aggiunti campi opzionali per dati degli enigmi, modalità del protagonista, quota dei piedi, lingua e brano/silenzio narrativo. I campi opzionali assenti ricevono i valori iniziali.
Il campo `player_flip_h` conserva il verso attuale del protagonista; gli ingressi
delle stanze configurano posizione `x` e verso `flip_h` nella stessa voce `entries`.
I progressi salvano lo stato nominato di ciascun oggetto per ambito, per esempio
`"progress": {"ep01_cabin": {"sink": "key_revealed", "door": "locked", "como": "closed"}}`.
Per i file delle versioni precedenti serve una nuova partita.
Prima di applicare i dati vengono controllati ID, tipi, duplicati, ambiti e stati ammessi.
I progressi assenti ricevono i valori iniziali, permettendo l'aggiunta di nuovi enigmi.
Il servizio scrive un temporaneo e sostituisce il file solo dopo la scrittura riuscita.

## Verifiche

Raccolta dei penny, salvataggio dei progressi e permanenza dell'achievement
(la suite usa file dedicati e simula gli altri due ritrovamenti solo nei test):

```powershell
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path godot --script res://tests/secrets_test.gd
```

Per catturare 0/3, 1/3 e 3/3 col renderer reale, esegui lo stesso comando senza
`--headless` e aggiungi `-- --capture-secrets`. Le immagini `pennies-*.png`
vengono salvate in `test-output/`; la cattura include una finestra 960×540,
senza sostituire una prova su un dispositivo mobile.

Adattamento dello schermo e clic attraverso scala e bande, su cinque risoluzioni landscape:

```powershell
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path godot --script res://tests/resolution_test.gd
```

Regressione automatica con la scena reale e input sintetici:

```powershell
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'C:\htdocs\_OLD\_GAMES\1899\godot' --script res://tests/prototype_test.gd
```

Copre cataloghi, ricette, percorso della cabina col solo sinistro, transizioni,
ripresa intermedia, rifiuto dei vecchi formati, file corrotti senza mutazioni parziali,
conversazione con mouse, input da tastiera/controller ignorato, pausa, passi temporizzati, animazioni,
movimento di altri personaggi, hotspot annidati/nascosti/rimossi e inventario scorrevole.
Il file di test è distinto dal salvataggio del giocatore e viene rimosso al termine.

Catture con il renderer reale, da eseguire senza `--headless`:

```powershell
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --path 'C:\htdocs\_OLD\_GAMES\1899\godot' --script res://tests/visual_check.gd --resolution 1280x720
```

Le immagini finiscono in `test-output/`, esclusa da Git e dall'importazione Godot.
I test non sostituiscono una prova manuale o una partita completa di EP01.

Regressione del refactor delle stanze e ripristino degli enigmi:

```powershell
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path godot --script res://tests/room_flow_test.gd
```

## Capacità condivise per il porting successivo

La [guida alle stanze](GUIDA-STANZE.md#estensioni-condivise-per-il-legacy) descrive le API con cui configurare le singole stanze. Il catalogo comprende nove stanze e il finale subacqueo. Le scene in `tests/fixtures/` sono ambienti tecnici esclusi dal catalogo.

- `scripts/actions/combination_controller.gd`: base delle scene combo, prepara sequenze senza effetti anticipati.
- `scripts/world/scene_subject.gd`: soggetti e interlocutori della scenografia indipendenti dagli hotspot.

Regressione delle capacità condivise, inclusi salvataggi v4, ingresso/ripristino, combinazioni narrative, modalità del protagonista, camera, animazioni, timer, tween, particelle, pausa, limiti di movimento e schermate:

```powershell
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path godot --script res://tests/legacy_capabilities_test.gd
```

Il test usa un file di salvataggio dedicato e lo elimina al termine.

## Partita automatica EP01

Il test attraversa tutte le stanze con le interazioni del gioco, prova una sconfitta
e una vittoria a poker, salva e ripristina gli enigmi in uno slot dedicato e verifica
la schermata finale. Dalla radice del repository eseguire il comando seguente.

```powershell
& 'C:/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path godot --script res://tests/episode_one_test.gd
```

Per la partita in inglese aggiungere `-- --english`. Per le catture omettere `--headless` e aggiungere `-- --capture`. I PNG vengono salvati in `godot/test-output/`.
