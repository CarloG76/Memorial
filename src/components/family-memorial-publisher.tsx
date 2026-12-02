"use client";
import {useEffect,useMemo,useState} from "react";
import Link from "next/link";
import {createBrowserSupabaseClient} from "@/lib/supabase/browser";
import "./family-memorial-publisher.css";

type Check={ready:boolean;issues:string[];name:string;status:string;already_published:boolean;share_token?:string|null;visibility?:"UNLISTED"|"PUBLIC"};
export function FamilyMemorialPublisher({memorialId,personName,contextKey,delegatedBy}:{memorialId:string;personName:string;contextKey?:string;delegatedBy?:"AGENCY"|"SUPERADMIN"}){
 const db=useMemo(()=>createBrowserSupabaseClient(),[]);
 const [check,setCheck]=useState<Check|null>(null);
 const [hash,setHash]=useState("");
 const [visibility,setVisibility]=useState<"UNLISTED"|"PUBLIC">("UNLISTED");
 const [approved,setApproved]=useState(false);
 const [busy,setBusy]=useState(false);
 const [error,setError]=useState("");
 const [token,setToken]=useState("");
 const [loading,setLoading]=useState(true);
 async function refresh(){
  setLoading(true);setError("");
  const [a,b]=await Promise.all([
   contextKey?db.rpc("family_publication_check_context",{target_memorial:memorialId,context_key:contextKey}):db.rpc("family_publication_check",{target_memorial:memorialId}),
   contextKey?db.rpc("family_publication_version_context",{target_memorial:memorialId,context_key:contextKey}):db.rpc("family_publication_version",{target_memorial:memorialId})
  ]);
  if(a.error||b.error||!a.data||!b.data){setError(a.error?.message??b.error?.message??"Controllo non disponibile");}
  else {const next=a.data as Check;setCheck(next);setToken(next.share_token??"");if(next.visibility==="PUBLIC"||next.visibility==="UNLISTED")setVisibility(next.visibility);setHash(String((b.data as {hash:string}).hash));}
  setLoading(false);
 }
 useEffect(()=>{void Promise.resolve().then(refresh);},[memorialId,db]);
 async function publish(){
  if(!check?.ready||busy||!approved||!hash)return;
  if(!window.confirm("Confermi la prima pubblicazione del memoriale di "+personName+"? La pagina diventerà accessibile tramite link."))return;
  setBusy(true);setError("");
  const args={target_memorial:memorialId,selected_visibility:visibility,approval:true,expected_content_hash:hash};
  const r=contextKey
   ?await db.rpc("family_publish_memorial_context",{...args,context_key:contextKey})
   :await db.rpc("family_publish_memorial",args);
  setBusy(false);
  if(r.error){setError("Pubblicazione non riuscita: "+r.error.message);return;}
  const result=r.data as {public_token:string};
  setToken(result.public_token);
  setCheck(p=>p?{...p,already_published:true,status:"PUBLISHED_ACTIVE",visibility}:p);
 }
 async function changeVisibility(){
  if(!check?.already_published||busy)return;
  if(!window.confirm("Confermi il cambio di visibilità a "+(visibility==="PUBLIC"?"Pubblico":"Riservato tramite link")+"?"))return;
  setBusy(true);setError("");
  const r=await db.rpc("family_set_memorial_visibility",{
   target_memorial:memorialId,selected_visibility:visibility,context_key:contextKey??null
  });
  setBusy(false);
  if(r.error){setError("Impossibile aggiornare la visibilità: "+r.error.message);return;}
  setCheck(p=>p?{...p,visibility}:p);
 }
 const link=token?"/memoriale/p/"+token:"";
 return <section className="fmp">
  <h2>Pubblicazione del memoriale</h2>
  {contextKey&&<p role="status"><strong>Operazione delegata · {delegatedBy==="AGENCY"?"Agenzia":"SuperAdmin"}</strong>. Stai pubblicando per conto della famiglia. La tua identità effettiva e il contesto saranno registrati nello storico.</p>}
  <p>Il responsabile familiare può pubblicare direttamente; Agenzia e SuperAdmin soltanto tramite «Entra come Famiglia» autorizzato. La pubblicazione non avviene automaticamente al pagamento o al salvataggio.</p>
  {loading?<p>Verifica dei requisiti…</p>:check?.already_published?
   <div><strong>Memoriale pubblicato</strong><p>Il memoriale è stato autorizzato dalla famiglia.</p>
    {link&&<Link href={link} target="_blank" rel="noopener noreferrer">Apri il memoriale pubblico ↗</Link>}
    <fieldset disabled={busy}>
     <legend>Gestione privacy dopo la pubblicazione</legend>
     <label><input type="radio" name={"published-visibility-"+memorialId} checked={visibility==="UNLISTED"} onChange={()=>setVisibility("UNLISTED")}/>
      Riservato tramite link (non indicizzato dai motori di ricerca)</label>
     <label><input type="radio" name={"published-visibility-"+memorialId} checked={visibility==="PUBLIC"} onChange={()=>setVisibility("PUBLIC")}/>
      Pubblico (indicizzabile dai motori di ricerca)</label>
     <p>Il collegamento e il QR permanente restano invariati. La rimozione dai motori di ricerca può richiedere tempo.</p>
     <button type="button" disabled={busy||visibility===check.visibility} onClick={()=>void changeVisibility()}>
      {busy?"Salvataggio…":"Salva visibilità"}</button>
    </fieldset>
   </div>:
   <>
    <h3>Verifica prima della pubblicazione</h3>
    {check?.ready?<p className="fmp-ready">Requisiti obbligatori verificati.</p>:
     <ul>{(check?.issues??[]).map(issue=><li key={issue}>{issue}</li>)}</ul>}
    <button type="button" className="fmp-secondary" onClick={()=>void refresh()}>Ricontrolla i dati salvati</button>
    <fieldset disabled={!check?.ready||busy}>
     <legend>Visibilità del memoriale</legend>
     <label><input type="radio" name={"visibility-"+memorialId} checked={visibility==="UNLISTED"} onChange={()=>setVisibility("UNLISTED")}/>
      Riservato tramite link: non compare in elenchi pubblici; chi possiede il link può accedere</label>
     <label><input type="radio" name={"visibility-"+memorialId} checked={visibility==="PUBLIC"} onChange={()=>setVisibility("PUBLIC")}/>
      Pubblico: autorizzo la disponibilità anche tramite ricerca e directory quando attivate</label>
     <label className="fmp-consent"><input type="checkbox" checked={approved} onChange={e=>setApproved(e.target.checked)}/>
      {contextKey?"Confermo di operare per conto della famiglia, di essere autorizzato a pubblicare i contenuti e le immagini e di avere verificato le necessarie autorizzazioni.":"Sono il responsabile familiare e autorizzo la pubblicazione del nome, dei contenuti e delle immagini del memoriale. Confermo di avere i diritti necessari sui materiali pubblicati."}</label>
     <button type="button" disabled={!approved||busy||!check?.ready} onClick={()=>void publish()}>{busy?"Pubblicazione…":"Approva e pubblica il memoriale"}</button>
    </fieldset>
   </>
  }
  {error&&<p role="alert" className="fmp-error">{error}</p>}
 </section>;
}
