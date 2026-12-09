export const AVATAR_BUCKET='trip-avatars';
const pattern=/^[0-9a-f-]{36}\/[0-9a-f-]{36}\/[0-9a-f-]{36}\.jpg$/;
export function avatarPath(value){const prefix='storage://'+AVATAR_BUCKET+'/';if(typeof value!=='string'||!value.startsWith(prefix))return null;const path=value.slice(prefix.length);return pattern.test(path)?path:null;}
export function ownAvatarPath(value,tripId,memberId){const path=avatarPath(value);return path?.startsWith(tripId+'/'+memberId+'/')?path:null;}
export function avatarReference(tripId,memberId,fileId){const path=tripId+'/'+memberId+'/'+fileId+'.jpg';if(!pattern.test(path))throw Error('Identidad de foto inválida.');return 'storage://'+AVATAR_BUCKET+'/'+path;}
