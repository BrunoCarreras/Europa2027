// Los secretos de invitacion van en el fragmento: no se envian en el Referer.
export function invitationFromHash(hash){const token=new URLSearchParams(hash.replace(/^#/, '')).get('invite');return token&&/^[0-9a-f]{64}$/.test(token)?token:null;}
export function invitationUrl(base,token){if(!/^[0-9a-f]{64}$/.test(token))throw new Error('Token de invitación inválido');const url=new URL(base);if(!['https:','http:'].includes(url.protocol))throw new Error('Dirección inválida');url.search='';url.hash=new URLSearchParams({invite:token}).toString();return url.href;}
export function normalizeRecoveryCode(code){return code.toLowerCase().replace(/[-\s]/g,'');}
export function validRecoveryCode(code){return /^[0-9a-f]{40}$/.test(normalizeRecoveryCode(code));}
