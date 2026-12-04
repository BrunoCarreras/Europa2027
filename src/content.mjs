// Es solo una ayuda de interfaz. La autorizacion real vive en la RPC SQL.
export function canRemoveOwnContent(kind,entry,memberId){
 if(!memberId||!entry||entry.deleted_at)return false;
 if(kind==='place')return entry.origin==='manual'&&entry.created_by===memberId;
 if(kind==='activity'||kind==='logistics')return entry.created_by===memberId;
 if(kind==='comment')return entry.user_id===memberId;
 return false;
}
export function visibleContent(places,activities,comments,participations){
 const active=activities.filter(a=>!a.deleted_at),ids=new Set(active.map(a=>a.id));
 return {places:places.filter(p=>!p.deleted_at),activities:active,comments:comments.filter(c=>!c.deleted_at&&ids.has(c.activity_id)),participations:participations.filter(p=>ids.has(p.activity_id))};
}
