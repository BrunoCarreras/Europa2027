import {useState,type FormEvent} from 'react';
import {ArrowRight,KeyRound,Link as LinkIcon} from 'lucide-react';
import {accessRpc,ensureAnonymousSession,type AccessResult} from './access';
import {validRecoveryCode} from './access-links.mjs';
export default function AccessPanel({invitationToken,onEntered,onPreview,onStart}:{invitationToken:string|null;onEntered:(result:AccessResult)=>Promise<void>;onPreview:()=>void;onStart:()=>void}){
 const [mode,setMode]=useState(invitationToken?'join':'recover'),[busy,setBusy]=useState(false),[error,setError]=useState('');
 async function submit(e:FormEvent<HTMLFormElement>){
  e.preventDefault();onStart();const form=new FormData(e.currentTarget);setBusy(true);setError('');
  try{
   const name=String(form.get('name')||'').trim(),code=String(form.get('code')||'').trim();
   if(mode==='join'&&!invitationToken)throw new Error('Abrí el enlace privado que compartió el organizador.');
   if(mode==='recover'&&!validRecoveryCode(code))throw new Error('Revisá el código: tiene cinco grupos de ocho caracteres.');
   await ensureAnonymousSession();
   const result=await accessRpc(mode==='join'?'join_trip_with_invitation':'recover_trip_profile',mode==='join'?{p_token:invitationToken!,p_name:name}:{p_code:code});
   await onEntered(result);
  }catch(e){setError((e as Error).message);}finally{setBusy(false);}
 }
 return <div className="access-panel"><p>La sesión queda guardada en este dispositivo.</p>
 <div className="segmented"><button disabled={busy} className={mode==='join'?'selected':''} onClick={()=>{setMode('join');setError('');}}><LinkIcon size={16}/>Primera vez</button><button disabled={busy} className={mode==='recover'?'selected':''} onClick={()=>{setMode('recover');setError('');}}><KeyRound size={16}/>Ya tengo un perfil</button></div>
 {mode==='join'&&!invitationToken?<div className="notice">Necesitás el enlace de invitación del organizador. Si ya participás desde otro dispositivo, usá tu código personal.</div>:<form className="form" onSubmit={submit}>{mode==='join'?<label>¿Cómo te llamás?<input name="name" required maxLength={80} autoComplete="given-name" placeholder="Tu nombre"/></label>:<><label>Código personal de recuperación<input name="code" required autoComplete="off" autoCapitalize="none" spellCheck={false} placeholder="xxxxxxxx-xxxxxxxx-xxxxxxxx-xxxxxxxx-xxxxxxxx"/></label><p className="hint">Vas a entrar a tu perfil con tus planes y gastos. Después te damos un código nuevo y el anterior deja de funcionar.</p></>}<button className="primary-button" disabled={busy}>{busy?'Conectando…':mode==='join'?'Ingresar al viaje':'Recuperar mi perfil'}<ArrowRight size={16}/></button></form>}
 {error&&<div className="error" role="alert">{error}</div>}<p className="hint">Escribir el nombre de otra persona no permite acceder a su perfil.</p><button className="text-button" disabled={busy} onClick={onPreview}>Ver sin ingresar</button></div>;
}
