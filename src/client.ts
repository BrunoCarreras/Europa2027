import { createClient,type SupabaseClient } from '@supabase/supabase-js';
const url=import.meta.env.VITE_SUPABASE_URL, key=import.meta.env.VITE_SUPABASE_ANON_KEY;
let client:SupabaseClient|null=null,error='';
try{
 if(url||key){
  if(!url||!key)throw new Error('Falta completar una de las dos variables de Supabase.');
  const parsed=new URL(url);if(!['http:','https:'].includes(parsed.protocol))throw new Error('La URL de Supabase no es válida.');
  if(key.startsWith('sb_secret_'))throw new Error('Usá una clave pública publishable o anon, nunca una secret.');
  let role='';try{role=JSON.parse(atob(key.split('.')[1]?.replaceAll('-','+').replaceAll('_','/')||'')).role;}catch{/* Las claves publishable no son JWT. */}
  if(role==='service_role')throw new Error('No uses service_role en el frontend. Reemplazá y revocá esa clave privada.');
  client=createClient(url,key,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:false}});
 }
}catch(e){error=(e as Error).message;}
export const supabase=client;
export const configurationError=error;
