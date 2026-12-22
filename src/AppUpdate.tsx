import {useRegisterSW} from 'virtual:pwa-register/react';

export default function AppUpdate(){
 const {needRefresh:[needRefresh],updateServiceWorker}=useRegisterSW({
  onRegisteredSW(_url,registration){
   if(!registration)return;
   const check=()=>{if(navigator.onLine)void registration.update().catch(()=>{});};
   window.addEventListener('online',check);
   document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible')check();});
   check();
  }
 });
 if(!needRefresh)return null;
 return <aside className="app-update" role="status"><span>Hay una versión nueva de la app. Guardá lo que estés editando y actualizá.</span><button type="button" className="primary-button" onClick={()=>void updateServiceWorker(true)}>Actualizar app</button></aside>;
}
