import type {Activity,Place,Comment,Participation} from './types';
export type ContentKind='place'|'activity'|'comment'|'logistics';
export function canRemoveOwnContent(kind:ContentKind,entry:{created_by?:string|null;user_id?:string;origin?:string;deleted_at?:string|null}|null,memberId:string):boolean;
export function visibleContent(places:Place[],activities:Activity[],comments:Comment[],participations:Participation[]):{places:Place[];activities:Activity[];comments:Comment[];participations:Participation[]};
