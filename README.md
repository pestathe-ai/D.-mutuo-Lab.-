# D. Mutuo Lab

Tiene d'occhio il tuo mutuo e ti avvisa quando conviene rinegoziare o fare la surroga. Un'app Dom Studio per Android.

## Novità v0.2
- **Analisi e proiezioni**: tasso massimo da accettare, solidità dell'occasione, costo dell'attesa, scenari a 1, 2 e 3 anni.
- Soglie di avviso **al mese**, separate per surroga e rinegoziazione.

## Cosa fa
- **Oggi**: verdetto (tieni, rinegozia, surroga), risparmio stimato, IRS a cui conviene muoversi.
- **Mutuo**: debito, piano di ammortamento, simulazione dei versamenti extra.
- **Casa**: valore, rapporto fra debito e valore, classe energetica, uso; registro delle spese con esportazione CSV.
- **Tassi**: IRS per durata, grafico, preventivi ricevuti.
- **Aspetto**: chiaro, scuro o automatico.
- **Notifiche**: occasioni, rata, polizza casa, IRS da aggiornare. Controllo una volta al giorno.

## Come stima il tasso
IRS sulla durata residua + spread medio, corretto per debito/valore, classe energetica e uso della casa.
Le correzioni sono ipotesi modificabili nelle impostazioni, non dati di una banca. Un preventivo vero le sostituisce.

L'IRS si legge una volta al giorno da CasaNinja, che lo riprende dal Sole 24 Ore. Il Sole vieta la lettura automatica
del proprio sito, quindi l'app non lo interroga. Se la lettura manca, si segue la curva dei rendimenti AAA della BCE
a partire dall'ultimo IRS noto (approssimazione), e dopo 10 giorni arriva un avviso per inserirlo a mano.

## Come nascono le proiezioni
Non sono previsioni. "Come si aspetta il mercato" è il tasso a termine implicito nella curva BCE; la fascia fra tassi più
bassi e più alti è una deviazione standard dei movimenti dell'ultimo anno (circa 2 casi su 3). Spread e casa restano come oggi.

## Limiti
- È una stima, non un'offerta né una consulenza finanziaria.
- Per il variabile usa il tasso di oggi e lo confronta con un fisso.
- La detrazione è stimata al 19% fino a 4.000 € di interessi l'anno.
- Android può ritardare il controllo giornaliero.

## Privacy
I dati restano sul telefono, senza account. L'app si collega solo alla BCE e a CasaNinja, senza inviare dati del mutuo.

Dati: Source: ECB Data Portal. Carattere: Sora (SIL Open Font License 1.1).
