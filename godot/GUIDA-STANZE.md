# Guida alla creazione e gestione delle stanze

Questa guida raccoglie le convenzioni di 1899 per aggiungere una stanza o
modificarne oggetti, enigmi e conversazioni. Vale anche per gli episodi successivi.
Per avvio, comandi e panoramica del progetto consulta il [README](README.md).

## Procedura di lavoro

1. Individua la stanza corrispondente nell'originale in `../EP_OLD/rooms/`.
   Leggi insieme `roomN.html` e `roomN.js`, poi i riferimenti necessari in
   `../EP_OLD/js/global.js`, `combo.js` e `dictionary.js`. Non dedurre
   le interazioni dalla sola grafica: controlla sequenze, condizioni ed effetti.
2. Elenca oggetti, personaggi, uscite e ingressi, risposte di esame,
   interazioni a mani libere, usi degli oggetti e combinazioni. Per ogni
   enigma identifica prerequisiti, stati iniziali e finali, oggetti ottenuti
   o consumati e ordine delle battute. Segnala eventuali parti mancanti
   nell'originale prima di inventare nuovi contenuti.
3. Usa la [cabina](scenes/rooms/ep01_cabin.tscn) e il suo
   [script](scenes/rooms/ep01_cabin.gd) come riferimento per oggetti ed enigmi;
   usa il [corridoio](scenes/rooms/ep01_corridor.tscn) per una stanza larga
   con scorrimento e passaggi. Riusa la struttura, senza copiare oggetti,
   progressi o sequenze che appartengono soltanto alla stanza di esempio.
4. Crea o aggiorna scena, script e registrazioni seguendo le sezioni sotto.
   Mantieni i comportamenti comuni nei componenti esistenti, le regole narrative
   nello script della stanza e le combinazioni nella scena combo dell'episodio.
   Commenta sempre il codice che scrivi.
5. Esegui i controlli della sezione [Verifica della stanza](#verifica-della-stanza).
   Quando cambiano API o convenzioni condivise, aggiorna anche questa guida.

## File da consultare o modificare

| Contenuto | File |
| --- | --- |
| Scena e logica della stanza | `scenes/rooms/epNN_<stanza>.tscn` e `.gd` |
| Metadati della stanza e ingressi | `scripts/data/room_definition.gd`, risorsa `definition` nella scena |
| Registro delle stanze | `scripts/data/world_catalog.gd`, `ROOM_SCENES` |
| Hotspot, raccolta e uscite | `scripts/hotspots/hotspot.gd`, `collectible.gd`, `room_exit.gd` |
| Helper ereditati dallo script della stanza | `scripts/world/room.gd` |
| Stati persistenti ammessi | `scripts/data/progress_schema.gd`, `SCOPES` |
| Oggetti d'inventario | `inventory_definitions` nella scena della stanza d'origine |
| Ricette | `scenes/episodes/epNN/combo.tscn` e `combo.gd` |
| Testi | `assets/dictionaries/epNN/dictionary.json` e catalogo `common` |
| Grafica | `assets/graphics/epNN_<stanza_origine>/` |

Le API effettive sono definite nei file indicati: controllale prima di
riusare un esempio. Per una normale aggiunta di contenuti usa il motore
esistente; modifica i componenti condivisi quando il requisito lo richiede.

## Aggiungere contenuti

### Episodi, ID e asset

Ogni episodio ha una cartella `scenes/episodes/epNN/`, con scena `epNN.tscn` e script
`epNN.gd`, come le stanze. Apri la scena, seleziona la radice ed espandi `definition`
nell'Inspector: la risorsa incorporata, basata su `scripts/data/episode_definition.gd`,
contiene ID, stanza e ingresso iniziali, sottofondo, chiavi dell'introduzione e percorso
dei dialoghi. Registra il percorso della scena in `WorldCatalog.EPISODES`.
Il catalogo legge la definizione senza istanziare la scena dell'episodio; le stanze
restano indipendenti e vengono istanziate una alla volta dal gestore delle stanze.
La proprietà `starting_episode` di `main.tscn` sceglie l'episodio per avvio e nuova partita.
L'ingresso della stanza definisce anche la posizione iniziale; musica e testi si aggiornano
quando una transizione o un caricamento porta a un altro episodio.

Convenzioni per i contenuti persistenti:

- Stanze e ambiti dei progressi: `epNN_<stanza>`, per esempio `ep01_cabin`.
- Oggetti dell'inventario: `epNN_<stanza_origine>_<oggetto>`, per esempio `ep01_cabin_bottle`.
- Testi dell'episodio: `epNN.<ambito>.<testo>`; risposte condivise: `common.<testo>`.
- Hotspot, nodi e ingressi: ID locali alla stanza, senza prefissi obbligatori.

Gli oggetti riutilizzati mantengono gli ID di origine anche negli episodi successivi.
Il servizio dei testi carica `assets/dictionaries/common/dictionary.json` e il catalogo dell'episodio;
i cataloghi già caricati restano disponibili. I testi della UI usano chiavi `common.ui.*`,
i nomi degli interlocutori `common.speaker.*` nel campo `speaker_key` dei personaggi e degli hotspot.
Un passo `SAY` indica chi parla tramite `subject_id`.
Pulsanti e aiuti condividono `texts.language` con i dialoghi e si aggiornano al cambio lingua.
Per un oggetto proveniente da un altro episodio,
la sua chiave carica su richiesta anche il catalogo di origine, senza cambiare episodio attivo.

Gli asset grafici sono organizzati in `assets/graphics/epNN_<stanza_origine>/`,
`assets/graphics/characters/<personaggio>/` e `assets/graphics/ui/` (inclusi i cursori).
Musica e futuri effetti vanno in `assets/audio/music/epNN/` e `assets/audio/sfx/`.
La ripetizione del sottofondo si imposta nelle proprietà di importazione dell'audio.
I file `.import` e `.gd.uid` si conservano in Git; la cache `.godot/` è esclusa.
Anche `tests/` è versionata, mentre `test-output/` contiene solo catture locali escluse.

### Stanze, oggetti e combinazioni

Ogni stanza ha due file in `scenes/rooms/`:

- **`epNN_<stanza>.tscn`**: fondale e nodi degli oggetti, con posizione, ordine di disegno,
  grafica, animazioni, area cliccabile e risposte statiche di esame e interazione.
- **`epNN_<stanza>.gd`**: estende `scripts/world/room.gd` e raccoglie azioni specifiche,
  conversazioni, risposte dipendenti dal progresso e sincronizzazione delle varianti grafiche.

Usa [la scena della cabina](scenes/rooms/ep01_cabin.tscn) e
[il suo script](scenes/rooms/ep01_cabin.gd) come modello. Una nuova stanza usa
il coordinatore e il motore delle sequenze già presenti. Le regole dei suoi
enigmi restano nello script della stanza.

Apri la scena della stanza e modifica direttamente i nodi nell'editor.
Gli oggetti semplici usano `Hotspot`, i raccoglibili `hotspots/collectible.gd`,
i passaggi `hotspots/room_exit.gd`; non occorrono scene o script per singolo oggetto.
Gli oblò condividono i fotogrammi, ma rimangono nodi distinti con ID propri.
Churchill conserva la propria scena riutilizzabile.

La radice contiene `definition` e `inventory_definitions`. L'elenco delle definizioni
inventario include anche oggetti ottenuti da enigmi o combinazioni, come chiave e
penna magnetica. Il catalogo lo legge dalle scene registrate in `WorldCatalog.ROOM_SCENES`
senza istanziarle. Serializza l'elenco anche quando è vuoto.
Il raccoglibile usa `item_id` per riferirsi alla definizione.

Le combinazioni appartengono all'episodio: `scenes/episodes/ep01/combo.tscn`, con
script `combo.gd`, contiene l'elenco incorporato `combination_definitions`, modificabile
nell'Inspector. Configura `combo_scene_path` nella definizione dell'episodio per
collegare la scena. Il catalogo legge le ricette dagli episodi registrati senza
istanziare nodi: penna e calamita si possono combinare anche fuori dalla cabina.
Ogni ricetta definisce ingredienti, oggetti consumati, risultati e risposta;
le combinazioni comuni restano simmetriche. Un episodio senza scena combo non aggiunge ricette.

Per aggiungere una stanza:

1. Crea scena e script omonimi; lo script estende `scripts/world/room.gd`.
2. Configura la risorsa incorporata `definition`: ID, episodio, percorso, larghezza,
   margine percorribile, quota dei piedi, scala e ingressi nominati.
3. Registra il percorso della scena in `WorldCatalog.ROOM_SCENES`.
4. Aggiungi i nodi degli oggetti con `hotspot_id` univoco nella stanza, posizione,
   area cliccabile (`hit_size`), grafica nel figlio `Visual` e risposte base.
   Inserisci le chiavi dei testi nel dizionario IT/EN dell'episodio. Per ogni
   uscita, configura la stanza di destinazione e il nome di un suo ingresso.
5. Inserisci le definizioni inventario nell'elenco della radice e le eventuali
   ricette nella scena combo dell'episodio.
6. Se un enigma ha uno stato persistente, dichiaralo in
   [`progress_schema.gd`](scripts/data/progress_schema.gd), dentro `SCOPES`.
   Usa l'ID della stanza come ambito, poi l'ID dell'oggetto e la lista degli
   stati ammessi. Il primo stato della lista è quello iniziale.
7. Prova la stanza entrando da un passaggio reale. Verifica esame,
   interazione a mani libere, tentativo con l'oggetto sbagliato e soluzione
   corretta. Se l'enigma è persistente, verifica anche il rientro, il
   caricamento e il ripristino dello stato iniziale in una nuova partita.

Lo script della stanza riceve `examine(state, hotspot_id)` per la lente e
`interact(state, hotspot_id, item_id)` per mano, bocca e porta, dopo l'avvicinamento.
Delega i casi semplici a `super.examine(...)` e `super.interact(...)` e restituisce righe
`ActionRow`, ciascuna con azioni `ActionStep`, per quelle specifiche. Gli effetti applicano le mutazioni soltanto
durante l'esecuzione, rivalutando il possesso degli oggetti.
Nella cabina, `interact()` restituisce la sequenza di ogni azione direttamente
nel ramo dell'oggetto. Battute, pose ed effetti si leggono insieme nella sequenza.
Controlla il possesso dell'oggetto richiesto e il progresso corrente prima
di costruire il ramo che risolve l'enigma. Churchill si avvicina al bordo
dell'hotspot per l'interazione. Se serve centrarlo, aggiungi una riga
`row([walkTo("player", hotspot_id, true)])` prima della posa.

Tutte le stanze ereditano i comandi `row(azioni, confirm, condition)`,
`say(subject, chiave)`, `spriteTo(subject, animazione, wait = false)`,
`walkTo(subject, hotspot, center = false)`, `leaveObj(oggetto)`,
`addObj(oggetto)` e `changeStatus(ambito, id_oggetto, stato)`.
Questi comandi preparano le azioni. La partita cambia quando il motore
esegue la riga. `state.get_progress(ambito, id_oggetto)` restituisce
lo stato nominato, mentre `changeStatus(ambito, id_oggetto, stato)`
lo fa applicare tramite `GameState.set_progress()`.

Il requisito opzionale `condition` è un `Callable` senza effetti che restituisce
un booleano; il motore lo controlla prima di eseguire qualsiasi azione della riga.
Se fallisce, mostra `common.cannot_use` e conclude la sequenza senza eseguire
le righe successive. I requisiti vanno rivalutati al passaggio che ne dipende.
Per esempio, `leaveObj("ep01_cabin_bottle")` consuma il
Bourbon soltanto quando parte la riga; chiamare direttamente `remove_item()`
mentre si costruisce la sequenza anticiperebbe il consumo.

`confirm` vale normalmente `true`. Con `row([...], false)` la riga
prosegue automaticamente anche se contiene una battuta, che resta visibile fino
alla prossima interazione. La cabina usa questa opzione per mantenere le risposte
immediate del recupero della chiave e della conclusione del versamento.

`sync_from_state(state)` richiama prima la versione comune, che aggiorna anche
gli hotspot nascosti, poi ricostruisce le varianti della stanza.
Le uscite indicano stanza e nome dell'ingresso; le coordinate appartengono alla
destinazione. Le richieste verso nodi nascosti o rimossi vengono scartate.
Gli hotspot vengono registrati una sola volta al caricamento della stanza, anche
se annidati: definiscili nella scena e usa la visibilità per mostrarli o nasconderli.
Gli hotspot creati a runtime non vengono registrati.

#### Quando separare le varianti di un oggetto

- Se lo sprite cambia in base allo stato, definisci hotspot indipendenti
  nella scena e alternane la visibilità in `sync_from_state()`, rendendo
  selezionabile una sola variante alla volta. Mappa, calamaio e comodino
  della cabina seguono questo criterio.
- Se lo sprite e l'area cliccabile restano uguali e cambiano soltanto
  risposte o azioni, mantieni un unico hotspot e gestisci le differenze
  in `examine()` e `interact()` in base al progresso. Lavandino e porta
  della cabina seguono questo criterio.

Le varianti rappresentano lo stesso oggetto narrativo: condividono il
progresso dell'oggetto o la memoria della raccolta, senza duplicare lo stato.
Un raccoglibile che scompare senza lasciare una variante, come la bottiglia,
usa invece la visibilità già gestita da `Collectible`.

#### Esempio completo: il comodino della cabina

1. Nella scena, crea due hotspot distinti: `como` con lo sprite chiuso
   e `como_opened` con lo sprite aperto. Imposta il secondo come nascosto
   nell'Inspector e configura la sua risposta di interazione.
2. Nello schema, registra `"como": ["closed", "opened"]` sotto `"ep01_cabin"`.
   Il progresso riguarda il comodino, quindi entrambe le varianti leggono
   lo stesso stato tramite `get_progress("ep01_cabin", "como")`.
3. In `interact()`, quando Churchill usa una chiave che possiede sul
   comodino chiuso, prepara il cammino al centro e, nella riga successiva,
   `changeStatus("ep01_cabin", "como", "opened")` insieme alla posa e
   alla battuta. Nella cabina la chiave viene consumata solo se ha già
   sbloccato anche la porta.
4. In `sync_from_state()`, chiama prima `super` e usa il progresso per
   rendere selezionabile una sola variante. Lo stesso passaggio si esegue
   dopo l'apertura, al rientro nella stanza e dopo un caricamento.

```gdscript
## Mostra l'hotspot che corrisponde allo stato salvato del comodino.
func sync_from_state(state: State) -> void:
    super.sync_from_state(state)
    var opened := state.get_progress("ep01_cabin", "como") == "opened"
    $como.visible = not opened
    $como_opened.visible = opened
```

Il calamaio e la mappa senza calamita usano lo stesso schema di visibilità,
ma leggono la raccolta della penna o della calamita da `state.collected`.
Un oggetto raccolto e poi consumato
resta registrato in `collected`, anche se non è più nell'inventario.

Per una **raccolta con cammino o posa propri**, vedi il ramo `"bottle"`
dello script della cabina. `Collectible.interact_with_pickup()` riceve
le righe da eseguire prima della raccolta e le azioni da eseguire nella
stessa riga della raccolta riuscita. Il controllo della disponibilità e
l'aggiunta all'inventario restano nel raccoglibile condiviso.

### Personaggi e sequenze

Il componente `world/character.gd` gestisce centro orizzontale, altezza, velocità,
animazioni e destinazione. Il marinaio nel corridoio è invece un normale hotspot statico,
con un figlio animato `Visual` e lo stesso avvicinamento ai bordi usato per gli oggetti.
Ogni personaggio ha un `character_id` usato dai passi della sequenza.

Una risorsa `action_sequence.gd` contiene `rows`, una lista di `ActionRow`.
Ogni riga contiene `actions`, una lista di `ActionStep` avviate insieme nello stesso frame.
Nell'Inspector si aggiunge prima la riga, poi le sue azioni: è una matrice con un numero
di colonne variabile per riga. Nelle room si usa `row([...])`; l'API
`Row.of([...])` / `Step.say(...)` rimane disponibile agli altri componenti.

- Ogni passo indica `subject_id`: `player` per Churchill, oppure il `character_id`
  di un altro personaggio o l'`hotspot_id` di un oggetto.
- `SAY`: il soggetto dice `text_key`; voce e posizione della battuta vengono dal suo `speaker_key`.
- `WALK`: il soggetto cammina fino al bordo di `target_hotspot_id`; con `center_on_hotspot = true` raggiunge invece il centro orizzontale. Se l'ID è vuoto usa `target_x`. Da codice: `Step.walkTo("player", "sink", true)` centra il personaggio sul lavandino, mentre `Step.walkTo("player", "sink")` lo porta al bordo.
- `ANIMATE`: personaggio, animazione e attesa facoltativa della sua conclusione.
- `WAIT`: durata in secondi.
- `LEAVE`: rimuove `item_id` dall'inventario, conservando la memoria della raccolta.
- `ADD`: aggiunge `item_id` all'inventario, usando i controlli sul catalogo e sui duplicati di `GameState`.
- `CHANGE_STATUS`: applica un progresso costruito da script con `changeStatus()`, usando la validazione di `GameState.set_progress()`.
- `CHANGE_ROOM`: stanza e ingresso nominato.
- `HIDE`: nasconde il soggetto nella stanza corrente. Per una scomparsa salvata nei progressi
  usa `changeStatus()` e ricostruisci la visibilità in `sync_from_state()`.

Le animazioni cicliche devono partire senza attenderne il completamento.
Per parlare e girarsi insieme si mettono `SAY` e `ANIMATE` nella stessa riga.
L'introduzione usa le chiavi dell'episodio e `introduction()` della stanza per aggiungere
la posa seduta alla prima riga e il ritorno in piedi alla chiusura.
Il comando iniziale avvia la prima riga; ogni clic successivo avvia una nuova riga immediata.
Come nel vecchio EP01, se una riga contiene `WALK`, `WAIT` o `ANIMATE` con attesa,
il motore attende tutte le sue azioni bloccanti e poi avvia automaticamente la riga successiva.
Ogni colonna conserva il proprio timer o personaggio: due cammini possono procedere insieme.
I clic durante l'attesa vengono ignorati, senza essere accodati; il menu sospende tutta la riga.
Per impostazione predefinita l'ultima riga con `SAY` richiede un clic per chiuderla;
con `confirm = false` termina da sola, come le righe finali senza battute.
`cancel()` ferma tutti i cammini attivi ed elimina le righe future, preservando gli effetti già applicati.
Le righe vuote e le attese nulle avanzano automaticamente. Le risorse restano immutate.
Due azioni di cammino/animazione sullo stesso personaggio sono incompatibili nella stessa riga;
un cambio stanza `CHANGE_ROOM` occupa una riga propria. Le righe invalide vengono annullate prima degli effetti.

Per esempio, nell'Inspector configura tre righe:

| Riga | Azione 1 | Azione 2 |
| --- | --- | --- |
| 1 | `SAY`: Churchill dice la frase 1 | `ANIMATE`: posa `back`, senza attesa |
| 2 | `WALK`: Churchill raggiunge `sink` | — |
| 3 | `SAY`: Churchill dice la frase 2 | — |

La prima riga avvia insieme frase e posa. Un clic avvia il cammino della seconda riga;
all'arrivo parte automaticamente la frase della terza. Un ultimo clic chiude la conversazione.

Le conversazioni narrative si scrivono nello script della stanza. Il ramo
`"interphone"` di `interact()` mostra le quattro battute e indica
`"interphone"` come soggetto delle risposte di Kelvin.
Le risorse `conversation` degli hotspot restano supportate per le conversazioni
configurate nell'Inspector. Il motore delle sequenze rimane condiviso.

## Verifica della stanza

- Controlla che stanza, episodio, hotspot, oggetti, testi e stati abbiano ID
  coerenti e che tutte le destinazioni e gli ingressi delle uscite esistano.
- Entra attraverso un passaggio reale e prova anche il ritorno. Controlla
  posizione dei piedi, limiti di cammino, scala, ordine di disegno,
  aree cliccabili e scorrimento nelle stanze larghe.
- Per ogni hotspot prova esame, mani libere, oggetto sbagliato e oggetto
  corretto. Verifica possesso e prerequisiti, entrambi gli ordini quando
  l'enigma lo consente, e ripeti l'interazione dopo la soluzione.
- Verifica che raccolte e combinazioni non duplichino gli oggetti e che
  i componenti consumati non riappaiano. Le varianti nascoste devono
  essere escluse dai bersagli e dal focus di tastiera/controller.
- Verifica ordine delle battute, soggetti, pose e cammini, azioni simultanee,
  avanzamento automatico e battute che restano fino all'interazione seguente.
  Controlla i testi in italiano e inglese.
- Per i progressi persistenti prova rientro, salvataggio/caricamento in uno
  stato intermedio e nuova partita. Lo stato visivo deve essere ricostruito
  dai progressi o da `collected`, senza dipendere dai nodi della visita precedente.

Usa i test pertinenti alla modifica. Dalla radice del repository:

```powershell
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path godot --script res://tests/room_flow_test.gd
& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path godot --script res://tests/vocabulary_test.gd
```

`room_flow_test.gd` verifica il percorso attualmente implementato: aggiungere
una stanza non estende automaticamente la sua copertura. Per nuovi enigmi
aggiungi verifiche dei comportamenti e della persistenza pertinenti.
Se cambi il motore delle sequenze, esegui anche `action_sequence_test.gd`;
per modifiche trasversali usa `prototype_test.gd`. Per cambiamenti grafici
controlla la stanza nel renderer reale. I test sintetici non provano da soli
la giocabilità completa o il funzionamento su controller fisico.

Riporta le verifiche effettivamente svolte e le parti rimaste da provare.
Ulteriori comandi per risoluzioni e catture sono nel [README](README.md#verifiche).
