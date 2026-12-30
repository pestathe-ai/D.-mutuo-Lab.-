# D. Mutuo Lab

Tiene d'occhio il tuo mutuo e ti avvisa quando conviene rinegoziare o fare la surroga. Un'app Dom Studio per Android.

## Cosa fa (v0.1)
- **Oggi**: verdetto (tieni, rinegozia, surroga), risparmio stimato, IRS a cui conviene muoversi.
- **Mutuo**: debito, piano di ammortamento, simulazione dei versamenti extra.
- **Casa**: valore, rapporto fra debito e valore, classe energetica, uso; registro delle spese con esportazione CSV.
- **Tassi**: IRS per durata, grafico, preventivi ricevuti.
- **Aspetto**: chiaro, scuro o automatico.
- **Notifiche**: occasioni, rata, polizza casa, IRS da aggiornare. Controllo una volta al giorno.

## Come stima il tasso
IRS sulla durata residua + spread medio, corretto per debito/valore, classe energetica e uso della casa.
Le correzioni sono ipotesi modificabili nelle impostazioni, non dati di una banca. Un preventivo vero le sostituisce.

L'IRS si legge a mano (per esempio sul Sole 24 Ore, che vieta l'estrazione automatica). Fra una lettura e l'altra
l'app segue i movimenti della curva dei rendimenti AAA pubblicata dalla BCE. È un'approssimazione: titoli di Stato
e swap di solito si muovono insieme, ma non sempre della stessa misura.

## Limiti
- È una stima, non un'offerta né una consulenza finanziaria.
- Per il variabile usa il tasso di oggi e lo confronta con un fisso.
- La detrazione è stimata al 19% fino a 4.000 € di interessi l'anno.
- Android può ritardare il controllo giornaliero.

## Privacy
I dati restano sul telefono, senza account. L'app si collega solo al portale dati della BCE e non gli invia dati del mutuo.

Dati: Source: ECB Data Portal. Carattere: Sora (SIL Open Font License 1.1).
