import type {Expense,Member} from './types';
export function cents(value:number|string):number;
export function equalShares(amount:number,participants:string[]):{user_id:string;cents:number}[];
export function sharedLedger(expenses:Expense[],members:Member[]):{total:number;unallocated:number;balances:{user_id:string;name:string;paid:number;share:number;balance:number}[];transfers:{from:string;to:string;cents:number}[]};
