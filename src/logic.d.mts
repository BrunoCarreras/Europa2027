import type {Activity,Participation} from './types';
export function normalize(value:string):string;
export function activeResponse(status:string):boolean;
export function safeUrl(value:string|null|undefined):string|undefined;
export function budget(activities:Activity[],participations:Participation[],userId:string):{estimated:number;confirmed:number;unknown:number;free:number};
export function overlap(a:Pick<Activity,'starts_at'|'duration_minutes'>,b:Pick<Activity,'starts_at'|'duration_minutes'>):boolean;
export function zonedInput(iso:string|null,zone:string):string;
export function toUtc(local:string,zone:string):string|null;
