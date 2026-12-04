import {supabase} from './client';
export type AccessResult={ok:boolean;error?:string;trip_id?:string;member_id?:string;recovery_code?:string;invitation_id?:string;invitation_token?:string;expires_at?:string;active?:number};
export async function accessRpc(name:string,args:Record<string,string>):Promise<AccessResult>{
 if(!supabase)throw new Error('Falta configurar la conexión con Supabase.');
 const {data,error}=await supabase.rpc(name,args);
 if(error){if(['PGRST202','42883'].includes(error.code))throw new Error('Falta aplicar el SQL actualizado de acceso por invitación en Supabase.');throw new Error(error.message);}
 const result=data as AccessResult;
 if(!result?.ok)throw new Error(result?.error||'No se pudo completar el acceso.');
 return result;
}
export async function ensureAnonymousSession(){
 if(!supabase)throw new Error('Falta configurar Supabase.');
 const current=await supabase.auth.getSession();if(current.error)throw current.error;
 if(current.data.session){if(!current.data.session.user.is_anonymous)throw new Error('Hay una sesión anterior en este dispositivo. Cerrala para ingresar con el enlace nuevo.');return;}
 const result=await supabase.auth.signInAnonymously();if(result.error)throw new Error('No se pudo abrir la sesión anónima: '+result.error.message);
}
