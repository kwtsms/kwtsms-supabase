// Who may use the dashboard. An admin is an Auth user with app_metadata.kwtsms_admin = true (only
// service_role can set app_metadata), or whose confirmed email is listed in KWTSMS_ADMIN_EMAILS.
// Related: sms-dashboard/index.ts

import { supabaseAdmin } from './db.ts'

export const NOT_ADMIN_MESSAGE = 'This account is not a dashboard admin. To make it one, run in the SQL ' +
  "editor, with this account's email: update auth.users set raw_app_meta_data = " +
  "coalesce(raw_app_meta_data, '{}'::jsonb) || '{\"kwtsms_admin\": true}' where email = 'you@example.com'; " +
  "See 'Who can open the dashboard' in the README."

export async function dashboardAccess(token: string): Promise<'admin' | 'not_admin' | 'signed_out'> {
  if (!token) return 'signed_out'
  try {
    // Asks Auth for the user: the token is verified and the metadata is the current one
    const { data: { user }, error } = await supabaseAdmin.auth.getUser(token)
    if (error || !user) return 'signed_out'
    if (user.app_metadata?.kwtsms_admin === true) return 'admin'

    const emails = (Deno.env.get('KWTSMS_ADMIN_EMAILS') || '')
      .split(',').map((email) => email.trim().toLowerCase()).filter(Boolean)
    const confirmed = user.email && user.email_confirmed_at ? user.email.toLowerCase() : ''
    return confirmed && emails.includes(confirmed) ? 'admin' : 'not_admin'
  } catch {
    return 'signed_out'
  }
}
