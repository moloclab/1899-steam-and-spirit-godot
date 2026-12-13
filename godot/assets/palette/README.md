# Palette 1899

La palette di riferimento estesa è **1899-64**: contiene 64 colori distinti, con i 32 colori di `1899-32` conservati esattamente e nello stesso ordine. Le versioni da 32 colori restano disponibili come base originale.

## File

- `1899-64.png`: palette pulita di 512 × 512 px, 8 × 8 campioni; le prime quattro righe contengono i 32 colori originali, le ultime quattro le aggiunte.
- `1899-64-preview.png`: anteprima con famiglie cromatiche e codici HEX. Contiene testo e sfondo: per importare i colori usare il PNG pulito.
- `1899-64.gpl`: palette per editor compatibili con il formato GIMP Palette.
- `1899-64.hex`: un codice HEX per riga, nello stesso ordine del PNG e del GPL.
- `1899-64.json`: colori, famiglie, base preservata e accenti campionati.

## Criterio delle 32 aggiunte

| Famiglia | Colori | Uso |
| --- | --- | --- |
| Neutri e metalli | 4 | Grigi intermedi per superfici metalliche e dettagli neutri. |
| Legno e terre | 4 | Ombre brune e passaggi meno saturi tra i marroni originali. |
| Incarnati e luci calde | 4 | Pelle, crema e un riflesso salmone, presente anche nel magnete. |
| Rossi e rame | 4 | Rosso più luminoso, rame medio e luci arancio pesca della moneta. |
| Oro e giallo | 4 | Passaggi dall'oro in ombra al giallo brillante del cursore. |
| Verdi intermedi | 4 | Verdi scuri e sfumature vegetali desaturate. |
| Turchesi medi | 4 | Colori esatti di `oblo.png`: `#37676C`, `#407176`, `#5E898F`, `#71AEA6`. |
| Blu, ombre e luci fredde | 4 | Ombre petrolio, grigi freddi e riflessi chiari. |

La base resta calda e desaturata. Il giallo `#FFD110`, il rosso luminoso e le luci ramate servono come accenti localizzati; i mezzi toni aggiunti permettono di collegarli al resto della palette. I turchesi ampliano la famiglia fredda per acqua, vetro e riflessi.

## Verifica

Esportazione del 13 dicembre 2026: 64 colori distinti, primi 32 invariati anche nell'ordine, formati HEX/GPL/JSON/PNG verificati. Gli accenti dichiarati come campionati sono stati controllati nei pixel visibili dei tre asset correnti.

Il confronto CIEDE2000 con la versione da 32 mostra una riduzione della distanza media da 8,50 a 3,27 per l'oblò, da 9,93 a 1,92 per il cursore e da 9,70 a 5,25 per la moneta. In nessuno dei tre asset restano colori con distanza superiore a 15 dal colore più vicino della nuova palette. Le misure sono un supporto al confronto cromatico, non richiedono corrispondenza esatta per ogni pixel.

Script di esportazione: `../../../output/palette/extend-64/build-palette.ps1` dalla radice di questa cartella, ovvero `output/palette/extend-64/build-palette.ps1` dalla radice del progetto 1899. Risultati del confronto: `output/palette/extend-64/comparison.json` dalla radice del progetto.

Le immagini del gioco non sono state modificate né rimappate alla palette.
