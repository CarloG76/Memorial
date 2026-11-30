"use client";
import {useEffect,useMemo,useState} from "react";
import {createBrowserSupabaseClient} from "@/lib/supabase/browser";
import {memorialPortraitSrc} from "@/lib/memorial-portrait-url";

// Existing static demo portraits remain ordinary image URLs. Uploaded portraits
// are private Storage objects: download() enforces RLS for editors and visitors.
const PREFIX="/storage/v1/object/public/memorial-portraits/";
const KEY=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$/i;

export function usePrivatePortrait(value:string|null|undefined){
 const db=useMemo(()=>createBrowserSupabaseClient(),[]);
 const [media,setMedia]=useState<{value:string;src:string;failed:boolean}|null>(null);
 useEffect(()=>{
  if(!value)return;
  if(!value.startsWith(PREFIX))return;
  const key=value.slice(PREFIX.length);
  if(!KEY.test(key))return;
  let active=true;
  let objectUrl="";
  void db.storage.from("memorial-portraits").download(key).then(({data,error})=>{
   if(!active)return;
   if(error||!data){setMedia({value,src:"",failed:true});return;}
   objectUrl=URL.createObjectURL(data);
   setMedia({value,src:objectUrl,failed:false});
  }).catch(()=>{if(active)setMedia({value,src:"",failed:true});});
  return ()=>{active=false;if(objectUrl)URL.revokeObjectURL(objectUrl);};
 },[db,value]);
 if(!value)return {src:"",failed:false,loading:false};
 if(!value.startsWith(PREFIX))return {src:memorialPortraitSrc(value),failed:false,loading:false};
 if(!KEY.test(value.slice(PREFIX.length)))return {src:"",failed:true,loading:false};
 if(media?.value===value)return {src:media.src,failed:media.failed,loading:false};
 return {src:"",failed:false,loading:true};
}
