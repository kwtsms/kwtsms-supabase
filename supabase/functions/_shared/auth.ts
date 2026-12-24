// Caller checks for internal functions
// Related: send-sms/index.ts, sms-cron/index.ts, sms-admin/index.ts

import { createHash, timingSafeEqual } from 'node:crypto'

const digest = (value: string) => createHash('sha256').update(value).digest()

// True only for the project's own service_role key. Does not trust anything inside the token.
export function isServiceKey(req: Request): boolean {
  const given = digest((req.headers.get('authorization') || '').replace(/^Bearer\s+/i, ''))
  return ['SUPABASE_SERVICE_ROLE_KEY', 'SERVICE_ROLE_JWT']
    .map((name) => Deno.env.get(name))
    .some((key) => !!key && timingSafeEqual(given, digest(key)))
}

// For send-sms and sms-cron. The signature is verified by the gateway (verify_jwt = true);
// this only rejects valid keys that are not a service_role key, such as the public anon key.
export function isServiceRole(req: Request): boolean {
  const token = (req.headers.get('authorization') || '').replace(/^Bearer\s+/i, '')
  try {
    const part = token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/')
    return JSON.parse(atob(part)).role === 'service_role'
  } catch {
    return false
  }
}
