# HMC – Hjälpmedelscentralen

Speldomän för verkstadsspelet HMC i Flutter/Flame, där en tekniker rekondar, packar och registrerar hjälpmedel under ett tidspressat arbetspass.

## Language

### Arbetsflöde & Stationer

**Hjälpmedel**:
En medicinteknisk enhet som anländer på bandet och passerar rekond, packning och datorregistrering innan den är klar.
_Avoid_: Produkt, pryl, item, object

**Bandet**:
Det inkommande transportbandet med 5 platser som rullar i mycket lugnt tempo; om bandet blir helt tomt matas nästa hjälpmedel fram snabbt, medan fullt band i 10 sekunder ger tidsstraff.
_Avoid_: Rullband, conveyor, kö

**Nödstopp**:
Den röd-gula säkerhetsknappen bredvid bandet som pausar bandets inmatning utan tidsstraff.
_Avoid_: Pausknapp, stoppknapp

**Rekondbänk**:
Arbetsstationen där upp till 3 smutsiga hjälpmedel rengörs och funktionstestas samtidigt.
_Avoid_: Tvättbänk, servicebänk

**Packningsbänk**:
Arbetsstationen där upp till 3 rekondade hjälpmedel förpackas till fraktpaket med innehållsetikett.
_Avoid_: Packbord, kartongbänk

**Datorn**:
Registreringsstationen med plats för 1 förpackat hjälpmedel samt tillhörande supporttelefon.
_Avoid_: Terminal, skrivbord

**Leverantörsportal**:
Fyrvalsdialog vid Datorn där brukarens namn måste matchas korrekt för portalbundna hjälpmedel.
_Avoid_: Portal-popup, inloggning

**Mellanlager**:
Den höga lagerhyllan uppe till höger för tillfällig förvaring av hjälpmedel utan att skiftklockan pausas.
_Avoid_: Hyllan, förråd, skåp

### Regler, Mål & Händelser

**Behovslista**:
En sekvens om 3 hjälpmedel som vid exakt ordningsföljd ger tidsbonus (+20 s) och poängbonus.
_Avoid_: Orderkö, uppdrag, beställning

**Felrapport**:
En allvarlig avvikelse orsakad av fel svar eller missat samtal i supporttelefonen; 3 felrapporter avslutar skiftet omedelbart.
_Avoid_: Straffpoäng, liv, varning

**Arbetspass**:
En spelomgång med vald passlängd: **Snabbpass** (3 minuter) eller **Heldagspass** (10 minuter, motsvarande 07:00–16:00).
_Avoid_: Bana, runda, nivå

**Akut-utryckning**:
Ett tidsmärkt prioriterat hjälpmedel på bandet som ger dubbel poäng och extra bonustid om det blir klart innan nedräkningen tar slut.
_Avoid_: VIP-order, blåljus-item, express-pryl

**Kaffe-boost**:
En tidsbegränsad hastighets- och arbetsbonus (+25 %) för teknikern som fås efter raster eller genom att dricka kaffe innan energin blir kritisk.
_Avoid_: Speed-boost, powerup

**Energi**:
Teknikerns uthållighet (0–100 %) som sjunker under skiftet och återställs till 100 % genom kaffe vid fikabordet eller schemalagda raster; under 25 % (**kritisk trötthet**) sänks gång- och arbetsfarten med 35 %.
_Avoid_: Stamina, HP, trötthetsmätare

**Verkstadsflyt**:
En kombomultiplikator som ökar poängutdelningen vid felfria leveranser i följd.
_Avoid_: Streak, combo-meter

### Styrning

**Smart Touch**:
Pekstyrning direkt på spelplanen där tryck på ett hjälpmedel eller en station automatiskt flyttar teknikern dit och utför nästa logiska handling.
_Avoid_: Tap-to-move, auto-play

**Turbo-tap**:
Upprepade snabba tryck på en aktiv arbetsstation för att tillfälligt öka arbetstempot under pågående auto-arbete.
_Avoid_: Button-mashing, spam-click

**Handkontroll**:
Fysisk Bluetooth- eller USB-spelkontroll (exempelvis 8BitDo Zero) som styr både teknikern på spelplanen och alla menyer och dialoger utan skärmtryck.
_Avoid_: Dosa, joystick, pad
