# Redesign degli asset di 1899 con PixelLab

Usare questa guida quando la richiesta indica PixelLab. [ASSET-REDESIGN-SPRITEFUSION.md](ASSET-REDESIGN-SPRITEFUSION.md) descrive il metodo Sprite Fusion e contiene i criteri condivisi di 1899 per riferimenti approvati, stile, palette, ingombro e integrazione in Godot.

## Scegliere lo strumento

| Obiettivo | Strumento PixelLab |
| --- | --- |
| Ridisegnare uno sprite intero | `create_image_pro`. Passare il PNG originale come riferimento del soggetto e un asset approvato come riferimento di stile. Indicare cosa riprendere da ciascuna immagine e impostare larghezza e altezza del canvas. |
| Modificare solo una parte dello sprite | `inpaint_image_pro_flash`. La maschera bianca delimita i pixel da rigenerare, quella nera protegge il resto dell'immagine. |
| Generare un nuovo movimento da un PNG | `animate_image`. Partire da un singolo fotogramma e descrivere il movimento. Per conservare una sequenza esistente, seguire la procedura sui singoli fotogrammi della guida condivisa. |

Per il redesign completo, usare un riferimento approvato della stessa categoria quando disponibile. Se si usa Churchill come guida di stile per un oggetto, chiedere solo il trattamento di contorno, ombre e dettaglio.

## Palette cromatica di riferimento

Usare i [campioni dei 128 colori di 1899](palette/1899-base-128-swatches.png) come guida visiva. La [tavola con codici HEX](palette/1899-base-128.png), il [file JSON](palette/1899-base-128.json) e il [file GPL](palette/1899-base-128.gpl) riportano gli stessi colori. Sono ammesse sfumature aggiuntive coerenti con i materiali, la luce e gli altri asset della scena. Mantenere continuità cromatica tra stati e fotogrammi dello stesso soggetto.

- Con `create_image_pro` usare il PNG originale per soggetto e colori dominanti, e l'asset approvato come immagine di stile. Aggiungere i campioni in `reference_images` con un campo `usage` che li indichi come guida per i soli colori e consenta sfumature aggiuntive. Con Churchill come riferimento di stile per un oggetto, impostare `style_copy` su `outline`, `detail` e `shading`.
- Impostare `palette` solo su richiesta esplicita di usare esclusivamente i colori forniti. Con `create_image_pro` questo parametro vincola i colori dei pixel generati ai codici HEX passati. Quando si usa anche un'immagine di stile, omettere `color_palette` da `style_copy`.
- Con `inpaint_image_pro_flash` descrivere nel prompt le tonalità da seguire e conservare come contesto i pixel protetti dalla maschera. Questo strumento accetta istruzioni cromatiche nel prompt e preserva esattamente i pixel fuori maschera.

## Preparare e generare

1. Individuare il PNG in `assets/graphics/` e verificare come viene usato in Godot. Annotare canvas, rettangolo visibile, trasparenza e ancoraggi. Per un atlas, estrarre il fotogramma pertinente.
2. Salvare copie di lavoro, maschere, output nativi e confronti in `../output/pixellab/<nome-asset>/`. Caricare solo gli input necessari a PixelLab. Per file locali usare `get_upload_url` e il riferimento `upload:<id>` quando l'immagine è troppo grande per essere trasmessa direttamente.
3. Per un ritocco Pro Flash, verificare le dimensioni e il costo con `get_pro_flash_capabilities`. L'inpaint accetta canvas da 32 a 256 px per asse, con lati multipli di quattro. Aggiungere margini trasparenti alla copia di lavoro se servono, mantenendo i pixel originali a scala 1:1. Usare una maschera della stessa misura, con solo bianco puro per rigenerare e nero puro per conservare. Includere sia i pixel da sostituire sia lo spazio trasparente che la nuova sagoma dovrà occupare. Usare l'output completo dello sprite.
4. Comunicare costo previsto e numero di candidati prima di avviare la generazione. Registrare strumento, prompt, input, eventuale seed, dimensioni e ID del job. Recuperare il risultato con `get_image`. Se una chiamata va in timeout, verificare il job o la galleria prima di riprovare, così da evitare un doppio addebito.

## Valutare e integrare

Mostrare l'originale e i candidati alla risoluzione nativa e in un ingrandimento nearest neighbor. Per un ritocco, confrontare i valori RGBA dell'output e della copia di lavoro su tutti i pixel neri della maschera. Misurare separatamente canvas e ingombro visibile, controllare il contorno scuro di un pixel, l'alpha binario e gli ancoraggi. Applicare la tolleranza del 95–105% per asse oppure il limite di 40×40 px per le icone inventario, come previsto nella [guida condivisa](ASSET-REDESIGN-SPRITEFUSION.md#valutare-i-risultati).

Dopo la scelta dell'utente, seguire la [procedura di integrazione in Godot](ASSET-REDESIGN-SPRITEFUSION.md#integrare-e-riutilizzare). Verificare nella scena coerenza cromatica, scala, offset, eventuali regioni degli atlas e punti di contatto.

## Prima prova con Churchill

Partire da `assets/graphics/characters/churchill/churchill-back-2.png` per provare la posa con le braccia alzate. Il PNG misura 38×100 px. Preparare una copia con larghezza compatibile con Pro Flash e proteggere testa, busto e gambe con la maschera. Controllare i pixel protetti, la leggibilità delle due braccia e l'allineamento dei piedi prima di proporre il risultato per la scena.

La prima prova ha usato un canvas di 40×100 px e ha restituito un ingombro visibile di 38×100 px. Il confronto RGBA ha confermato che i 2.984 pixel protetti dalla maschera sono rimasti identici. Il candidato è da valutare. [Confronto](../output/pixellab/churchill_up/confronto.png) · [Metadati](../output/pixellab/churchill_up/metadata.json)

[Documentazione PixelLab MCP](https://api.pixellab.ai/mcp/docs)
