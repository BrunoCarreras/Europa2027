export const AVATAR_BUCKET:string;
export function avatarPath(value:string|null|undefined):string|null;
export function ownAvatarPath(value:string|null|undefined,tripId:string,memberId:string):string|null;
export function avatarReference(tripId:string,memberId:string,fileId:string):string;
