// Notes when kwtSMS refuses the login saved in sms_settings; the dashboard shows it
// Related: sms-cron/index.ts, sms-admin/index.ts, send-sms/index.ts, migrations/019_login_refused.sql

import { supabaseAdmin } from './db.ts'
import { error as logError } from './logger.ts'

interface Answer {
  result?: string
  code?: string
}

// Only ERR003 sets the note and only an accepted request clears it. Never throws: a note must not
// turn a sent message into an error.
export async function noteLogin(answer: Answer | null | undefined): Promise<void> {
  const refused = answer?.code === 'ERR003'
  if (!refused && answer?.result !== 'OK') return
  try {
    const { error } = await supabaseAdmin
      .from('sms_settings')
      .update({ login_refused: refused })
      .eq('id', 1)
      .neq('login_refused', refused)
    if (error) logError('login', 'Failed to save the login state', { error: error.message })
  } catch (err) {
    logError('login', 'Failed to save the login state', { error: (err as Error).name })
  }
}
