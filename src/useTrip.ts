import {useCallback,useEffect,useRef,useState} from 'react';
import type {Session} from '@supabase/supabase-js';
import {supabase} from './client';
import {visibleContent} from './content.mjs';
import type {Activity,Comment,Expense,Logistics,Member,Movement,Participation,Place,Trip} from './types';
type Data={memberId:string;trip:Trip|null;trips:Trip[];members:Member[];places:Place[];activities:Activity[];participations:Participation[];comments:Comment[];movements:Movement[];logistics:Logistics[];expenses:Expense[];stays:{city_id:string;start_date:string|null;end_date:string|null}[]};
const empty:Data={memberId:'',trip:null,trips:[],members:[],places:[],activities:[],participations:[],comments:[],movements:[],logistics:[],expenses:[],stays:[]};
export function useTrip(){
 const [session,setSession]=useState<Session|null>(null),[data,setData]=useState<Data>(empty),[loading,setLoading]=useState(!!supabase),[error,setError]=useState(''),[tripId,setTripId]=useState('');
 const version=useRef(0),sessionRef=useRef<Session|null>(null);
 useEffect(()=>{if(!supabase)return;let active=true;supabase.auth.getSession().then(({data,error})=>{if(!active)return;if(error)setError(error.message);sessionRef.current=data.session;setSession(data.session);setLoading(false);});const {data:listener}=supabase.auth.onAuthStateChange((_event,s)=>{version.current++;if(sessionRef.current?.user.id!==s?.user.id)setData(empty);sessionRef.current=s;setSession(s);});return()=>{active=false;listener.subscription.unsubscribe();};},[]);
 const refresh=useCallback(async()=>{
  if(!supabase||!sessionRef.current){setData(empty);setLoading(false);return;}const current=++version.current;setLoading(true);
  try{
   const tr=await supabase.from('trips').select('*').order('start_date');if(tr.error)throw tr.error;
   const trips=tr.data as Trip[],trip=trips.find(t=>t.id===tripId)||trips[0];
   if(!trip){if(current===version.current){setData({...empty,trips});setError('');}return;}
   const identity=await supabase.rpc('current_member_user_id',{t:trip.id});if(identity.error)throw identity.error;
   const tables=['trip_members','places','activities','participations','comments','movements','logistics','expenses','trip_cities'] as const;
   const results=await Promise.all(tables.map(table=>{let q=supabase!.from(table).select('*').eq('trip_id',trip.id);if(table==='movements')q=q.order('created_at',{ascending:false}).limit(40);return q;}));
   const failed=results.find(r=>r.error);if(failed?.error)throw failed.error;
   if(current!==version.current)return;
   const rows=results.map(r=>r.data||[]);
   const visible=visibleContent(rows[1] as Place[],rows[2] as Activity[],rows[4] as Comment[],rows[3] as Participation[]);
   setData({memberId:identity.data as string,trip,trips,members:rows[0] as Member[],...visible,movements:rows[5] as Movement[],logistics:(rows[6] as Logistics[]).filter(l=>!l.deleted_at),expenses:rows[7] as Expense[],stays:rows[8] as Data['stays']});setError('');
  }catch(e){if(current===version.current)setError((e as Error).message);}finally{if(current===version.current)setLoading(false);}
 },[tripId]);
 useEffect(()=>{void refresh();},[session,refresh]);
 useEffect(()=>{if(!supabase||!data.trip)return;let timer:ReturnType<typeof setTimeout>;const id=data.trip.id;const channel=supabase.channel('trip:'+id).on('postgres_changes',{event:'*',schema:'public'},()=>{clearTimeout(timer);timer=setTimeout(()=>void refresh(),250);}).subscribe(status=>{if(status==='SUBSCRIBED')void refresh();if(status==='CHANNEL_ERROR'||status==='TIMED_OUT')setError('Se perdió la conexión en vivo. Usá Actualizar o esperá la reconexión.');});const reconnect=()=>void refresh();window.addEventListener('online',reconnect);return()=>{clearTimeout(timer);void supabase!.removeChannel(channel);window.removeEventListener('online',reconnect);};},[data.trip?.id,refresh]);
 async function mutate(action:()=>PromiseLike<{error:{message:string}|null}>){if(!supabase||!session||!data.trip)throw new Error('Ingresá con tu cuenta para guardar los cambios.');const result=await action();if(result.error)throw new Error(result.error.message);await refresh();}
 return {session,data,loading,error,refresh,mutate,setTripId};
}
