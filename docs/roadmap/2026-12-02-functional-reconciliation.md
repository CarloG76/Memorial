# MEMORIAL — Roadmap funzionale riconciliata
**Data:** 2026-12-02 · **Baseline tecnica:** GitHub `main`, Supabase Memorial (progetto `ojzkikhtcrqcpsvhepbp`), Testiny `MEMOR` / TR-1.  
**Fonti decisioni:** chat MEMORIAL del 15/10, 19/10, 30/10, 24–27/11 e 02/12; master `01_DECISIONI.md` e `02_APERTI.md`; `docs/audits/2026-11-24-functional-inventory.md`; `docs/testing/2026-11-24-functional-testbook.md`; roadmap 27/11. 
**Regola:** le decisioni successive approvate prevalgono sugli importi storici del master; il repository e il database live determinano se qualcosa è implementato. Non far passare un test CI per un E2E autenticato reale.

## Esecuzione roadmap — 2 dicembre 2026
- **FAM-02: implementato (PR #13).** Dopo la prima pubblicazione il responsabile Famiglia e gli operatori con contesto familiare autorizzato possono modificare `PUBLIC`/`UNLISTED` con RPC dedicate, audit, senza modificare token/QR. SEO dinamico: `PUBLIC` indicizzabile, `UNLISTED` noindex. Test PostgreSQL su owner, tenant, delega revocata, audit e idempotenza: PASS; UAT autenticata ancora da effettuare. La directory ricercabile dei soli PUBLIC resta nel backlog VIS-05.
- **FAM-01: bug Premium corretto (PR #14).** Proposte visitatore consentite ai Premium reali e DEMO `PUBLIC` o `UNLISTED` purché pubblicati e coperti. Edge v4 richiede token per `UNLISTED` e persiste `is_demo` reale. La RPC di rate limit resta riservata al service_role, con test SQL PASS per Standard, scaduto, non pubblicato. **Altre capability Premium** (video/commenti e email anniversario personalizzate) sono ancora da implementare nei rispettivi incrementi e richiedono la decisione sui limiti media.
- Restano **FAM-03** PIN con gate lato server e protezione degli oggetti media, **FAM-04** consensi, **FAM-05/06** riconciliazione media e UAT. Nessun test Testiny marcato PASS senza esecuzione.
- Stripe PR #10 resta isolata.

## Legenda verificabilità
- **IMPLEMENTATO:** codice UI + RPC/db o endpoint effettivamente individuati; non implica UAT superata.
- **PARZIALE:** è realizzato un sottoflusso, non tutto il requisito concordato.
- **ASSENTE:** non esiste la pipeline operativa individuabile nel repository e/o nel database.
- **DA COLLAUDARE:** realizzato, ma manca prova end-to-end con identità test, refresh e permessi negativi.
- **DEMO:** operazione simulata, non economica o di produzione.
- **DECISIONE APERTA:** non implementare regole contrattuali irreversibili a intuito.

## 0. Baseline già completata (non riprogettare)
| Area | Stato preciso | Evidenza / limite |
|---|---|---|
| Architettura, Auth SSR e 4 superfici | IMPLEMENTATO; E2E da collaudare | Next.js, Supabase; SuperAdmin/Agenzia/Famiglia/Visitatore |
| Agenzia catalogo, memoriali, team e anagrafica | IMPLEMENTATO; E2E da collaudare | Dashboard, invito operatori, stato/filtri/schede, scheletro |
| Entitlement prime 2 attivazioni gratuite | IMPLEMENTATO; E2E da collaudare | `agency_create_free_memorial` e `agency_free_entitlements_status` |
| Famiglia editor nome, dedica, biografia, timeline | IMPLEMENTATO; E2E da collaudare | `family-memorial-content-editor.tsx`; RPC family dirette/contestuali |
| Famiglia ritratto JPG/PNG/WebP ≤5MB | IMPLEMENTATO; E2E da collaudare | Storage privato, policy upload e read, RPC con audit; PR #11/#12 integrate 30/11 |
| Famiglia sfondi/anteprima privata | IMPLEMENTATO; E2E da collaudare | `family-background-editor.tsx`, preview autorizzata |
| Famiglia galleria PREMIUM CRUD e moderazione | IMPLEMENTATO; E2E da collaudare | `family-gallery-editor.tsx`, `family_gallery_*`; Storage privato |
| Ricordi familiari auto-approvati | IMPLEMENTATO; E2E da collaudare | `family_create_direct_memory` |
| Moderazione ricordi visitatore | IMPLEMENTATO; E2E da collaudare | Edge `visitor-memory-flow`, `family-visitor-memories.tsx` |
| Prima pubblicazione Famiglia e delegata | IMPLEMENTATO; E2E da collaudare | Check prerequisiti, content hash, approvazione, audit, `UNLISTED/PUBLIC`, token |
| Deleghe Agenzia/SuperAdmin come Famiglia | IMPLEMENTATO; E2E da collaudare | contesti temporanei, RPC scoped, audit, revoca; PR #11 |
| QR permanente e stampabile | IMPLEMENTATO; scansione e flusso browser da collaudare | `/r/[code]`, SVG/PNG, codice immutabile e resolver |
| Listino novembre e checkout DEMO | IMPLEMENTATO come listino/DEMO, **non** come vendita reale | Catalogo PAYG/Pro; Stripe PR #10 isolata |
| UAT | **NON ESEGUITA** | Testiny MEMOR: 84 casi, TR-1 tutti `NOT RUN` alla verifica 02/12 |
 
## F1 — Chiudere Famiglia senza riscrivere gli editor
**Ordine interno:**
- **FAM-01 [gap reale / P0]** Requisiti capability Standard/Premium oltre alla galleria. La RPC galleria impone `PREMIUM`; predisporre matrice canonica per ricordi ricchi, video/commenti ed email Premium, verificando vincoli backend prima dei nuovi controlli UI. Non interpretare `tier` come se fossero già presenti tutti i servizi previsti.
- **FAM-02 [gap reale / P0]** Impostazioni privacy dopo la pubblicazione: gestire variazione `UNLISTED↔PUBLIC`, audit, directory e indicizzazione. Il radio esiste **solo nella prima pubblicazione**; pagina `/memoriale/p/[token]` è `robots:index:false` per ogni memoriale. Default UNLISTED.
- **FAM-03 [gap reale / P0]** PIN opzionale per accesso visitatore, con verifica server-side, tentativi/rate limit e compatibilità QR stabile. Nessun campo PIN / RPC rilevato nell'attuale DB.
- **FAM-04 [gap reale / P1]** Consensi granulari e modificabili, non soltanto checkbox approvazione pubblicazione; revoca, destinatari/contatti, audit e policy. Non confondere consenso di pubblicazione già funzionante con preferenze GDPR complete.
- **FAM-05 [hardening / P1]** Media: riconciliazione degli orfani Storage dopo errori o delete, verifica dimensioni, link, persistenza dopo refresh. Bucket `memorial-gallery` e `memorial-portraits` privati; `memorial-approved` tuttora pubblico, merita verifica nel flusso visitatore. Eliminazione ritratto orfano attualmente disponibile soltanto best-effort a seguito di fallimento RPC.
- **FAM-06 [test / P0]** UAT reale per OWNER, EDITOR autorizzato, VIEWER, agenzia delegata, SuperAdmin delegato; upload/edit/refresh, cross-tenant, contesto scaduto, consenso/pubblicazione, galleria Std vs Premium. No dati personali reali; staging/fixture, non pubblicare Gino sulla produzione.
**DoD:** tutte le modifiche a privacy/tier sono applicate in DB/API (non solo UI); accesso anonimo provato per bozza/pubblicato/scaduto, PIN on/off, permessi negativi e refresh; evidenze in Testiny.

## F2 — Inviti e notifiche (riuso dei flussi presenti)
- **INV-01 [implementato / test]** Inviti Agenzia Owner/Operator e Famiglia, token hash, scadenza, revoca/accettazione ed email verificata nell'RPC `accept_family_invitation`. Non ricreare tabelle e wizard esistenti.
- **INV-02 [gap reale / P0]** Spedizione effettiva email del link Famiglia e notifiche di workflow con provider, template, opt-out dove applicabile; oggi `agency-free-memorial.tsx` produce e fa copiare manualmente il link con validità 72h.
- **INV-03 [gap reale / P0]** Outbox persistente, idempotenza, error handling e retry/backoff, tracciamento invio/consegna: la snapshot notifiche in workspace non è prova di recapito.
- **INV-04 [gap / P1]** Reinvio token scaduto, revoca, cambio destinatario, audit, mantenendo sicurezza antifrode.
- **INV-05 [test / P0]** Invito → email → registrazione/verifica email → membership corretta → accesso Famiglia, senza escalation dei ruoli; duplicati/scadenza/cross-tenant.
**DoD:** inviti realmente consegnati e tracciati, nessuna duplicazione su retry, link scaduto respinto, test browser e provider sandbox/staging.

## F3 — Visitatore
- **VIS-01 [implementato / test]** Pagina pubblica token, pensieri/ricordi approvati e proposta foto con moderazione; test UI/abusi.
- **VIS-02 [gap reale / P0]** Messaggio privato: form pubblico → coda moderazione Famiglia → scelta destinatari abilitati → invio email dopo approvazione. I bottoni oggi sono dimostrativi, non operativi; mai esporre recapiti.
- **VIS-03 [gap reale / P0]** Consensi indipendenti, email facoltativa verificata, gestione/revoca recapiti e accesso ai propri contributi tramite identificazione leggera; nessuna registrazione visitatore obbligatoria.
- **VIS-04 [gap reale / P0]** Abusi: rate limit persistente, antispam, deduplica upload, moderazione contenuti e log essenziali senza PII pubbliche.
- **VIS-05 [gap/P1]** Directory e ricerca soltanto per PUBLIC, nessuna indicizzazione per UNLISTED, PIN coerente con FAM-03.
**DoD:** contenuti PENDING non raggiungibili anonimamente; email private solo dopo approvazione; percorsi abusivi negati; mobile e accessibility.

## F4 — Conservazione (non scambiare covered_until per sistema di rinnovi)
- **CON-01 [parziale]** `covered_until`, `first_published_at`, `qr_code` e redirezione da link permanente funzionano; non equivalgono a rinnovo/garanzia contrattuale.
- **CON-02 [gap reale / P0]** Contratti di durata (primo anno incluso, 3/5/10 anni) e rinnovi B2B, scadenze/notifiche 90/60/30 giorni, riattivazione €10 oltre tariffa; idempotenza e mantenimento QR/link.
- **CON-03 [gap reale / P0]** Memorizzazione ed export dei contenuti, snapshot statici post anno 1, check integrità, backup/restore verificato.
- **CON-04 [gap reale / P1]** Anniversari morte/compleanno/entrambi, finestra scrittura 7 giorni, template Premium personalizzabile, deduplica e opt-out.
- **CON-05 [gap reale / P0]** Continuità dei memoriali già pagati quando l'agenzia chiude; non cancellare/invalidare QR per cambio piano.
- **CON-06 [decisioni aperte]** Grace period, retention/cancellazione GDPR, upgrade durata, timezone e 29 febbraio: non inventare policy contrattuali.
**DoD:** tempo simulato, scadenza/rinnovo/recovery, URL stabile, file esportato verificato, reminder non inviato dopo opt-out o scadenza.

## F5 — Stripe PAYG / PRO, dopo ciclo funzionale
- **PAY-01 [parziale fuori main]** PR #10 `feature/stripe-payments`: checkout Stripe Sandbox, ordine e webhook firmato/idempotente proposti; non integrati e NON attivi in produzione. Catalogo prezzi in `main` separato.
- **PAY-02 [gap reale]** Fulfillment dopo pagamento: un ordine → un memoriale skeleton → invito Famiglia, persistente e idempotente; pagamento non pubblica.
- **PAY-03 [gap reale]** Pro mensile/annuale, cambi piano mese civile successivo, crediti/eventuale bundle secondo decisioni vigenti, annullamento, recovery, riconciliazione, fatture e imposte.
- **PAY-04 [gate]** Confrontare decisioni datate: listino operativo novembre **PAYG Standard 19,90 / Premium 22,90; Pro mensile 39,90, Standard 13,90, Premium 16,90; Pro annuale 379, Standard 11,90, Premium 14,90**; le prime 2 attivazioni gratuite per nuove agenzie. Prezzi iniziali 5,90/9,90 e logiche 3 crediti sono storici e NON vanno applicati senza riconciliazione esplicita.
- **PAY-05 [decisioni aperte]** IVA/fatturazione elettronica, politiche downgrade e rinnovi, Stripe Connect crowdfunding previa approvazione legale/provider.
**DoD:** eventi Stripe ripetuti non duplicano entitlements, nessun denaro reale in UAT, prova sandbox end-to-end e verifiche contabili.

## Prossimi incrementi concreti (ordine di esecuzione)
| Incremento | Tipo | Percorso tecnico | Accettazione |
|---|---|---|---|
| S1 · Messa a punto Famiglia | sviluppare | FAM-01/FAM-02, RPC di controllo tier e settings privacy | PATCH/DB deny cross-tenant; cambio visibility coerente, link stabile |
| S2 · Accesso riservato | sviluppare | FAM-03, PIN con gate server | accesso senza PIN negato; QR stabile; reset/revoca |
| S3 · Consensi e media | sviluppare+hardening | FAM-04/FAM-05 | privacy/audit e niente file esposti o orfani |
| S4 · Vertical slice Famiglia | collaudare | FAM-06, Testiny FT-025…043, 059…075, 076…084 | esiti registrati, niente `NOT RUN` sui percorsi core |
| S5 · Inviti notificati | sviluppare+test | INV-02…INV-05 | mail effettiva, retry, token scaduto, accettazione |
| S6 · Visitatore completo | sviluppare+test | VIS-02…VIS-05 | messaggi moderati, consensi, sicurezza |
| S7 · Conservazione | sviluppare+test | CON-02…CON-06 | rinnovi/snapshot/QR/backup/anniversari |
| S8 · Stripe | integrare+completare | PAY-01…PAY-05 | pagamento sandbox → un solo skeleton, subscription e fatture |

## Evidenze recenti e attenzione all'obsolescenza documentale
- PR #11 e #12 integrate in `main`, migrazioni Supabase attive: entrambe le privacy policies ritratti/galleria private. Audit del 24/11 e roadmap del 27/11 riportano talvolta le condizioni precedenti: NON riprendere quei gap come lavoro da rifare.
- Verifica SQL 02/12: `memorials` contiene `tier`, `visibility`, `first_published_at`, `covered_until`, `public_token`, `qr_code`; non contiene campi PIN. RPC presenti: `family_gallery_*`, editor, publication e delegation, invite acceptance. Tabelle messaggistica privata/anniversari/archivio non individuate. Bucket `memorial-portraits` e `memorial-gallery` privati, `memorial-approved` pubblico.
- Testiny MEMOR, TR-1, 84 casi, **84 `notrun`** al 02/12. Test CI RLS/build sono evidenza diversa.
- Business: il master 20/10 documenta regole storiche, mentre prezzi novembre e roadmap/decisioni successive prevalgono. Le questioni ancora aperte in `02_APERTI.md` devono restare aperte, non diventare codice arbitrario.
