import type {Metadata} from "next";
import {notFound} from "next/navigation";
import {createServerSupabaseClient} from "@/lib/supabase/server";
import {PublicMemorialDemo,type DemoMemorial} from "@/components/public-memorial-demo";

export const dynamic="force-dynamic";
type PageProps={params:Promise<{token:string}>};
type PublicMemorial=DemoMemorial&{visibility?:"PUBLIC"|"UNLISTED"};

// Both the page and its SEO metadata use the same authorized public projection.
// Never infer PUBLIC from an unpredictable URL: UNLISTED is not discoverable.
async function loadMemorial(token:string):Promise<PublicMemorial|null>{
 if(!/^[0-9a-f]{48}$/.test(token))return null;
 const db=await createServerSupabaseClient();
 const {data,error}=await db.rpc("get_published_memorial_by_token",{share_token:token});
 if(error||!data||typeof data!=="object")return null;
 const memorial=data as PublicMemorial;
 if(!memorial.memorial_id||!memorial.name||!Array.isArray(memorial.memories)||!Array.isArray(memorial.thoughts))return null;
 return memorial;
}

export async function generateMetadata({params}:PageProps):Promise<Metadata>{
 const {token}=await params;
 const memorial=await loadMemorial(token);
 if(!memorial||memorial.visibility!=="PUBLIC")return {
  title:"Memoriale · Una storia da custodire",
  robots:{index:false,follow:false,nocache:true}
 };
 return {
  title:memorial.name+" · Memoriale",
  description:"Un ricordo dedicato a "+memorial.name,
  robots:{index:true,follow:true},
 };
}

export default async function PublishedMemorial({params}:PageProps){
 const {token}=await params;
 const memorial=await loadMemorial(token);
 if(!memorial)notFound();
 return <PublicMemorialDemo data={memorial} shareToken={token}/>;
}
