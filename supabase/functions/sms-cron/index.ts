// sms-cron: daily sync for balance, sender IDs, coverage. Retries stuck queue rows.
// Called by pg_cron daily at 06:00 Kuwait time (03:00 UTC)
// Related: _shared/kwtsms-client.ts, _shared/db.ts

import { supabaseAdmin } from '../_shared/db.ts'
import { isServiceRole } from '../_shared/auth.ts'
import { getBalance, getSenderIds, getCoverage } from '../_shared/kwtsms-client.ts'
import { noteLogin } from '../_shared/login.ts'
import { UNKNOWN_OUTCOME_TEXT } from '../_shared/constants.ts'
import { log, debug, error as logError, setDebugLogging } from '../_shared/logger.ts'

Deno.serve(async (req) => {
  const ctx = 'sms-cron'

  if (!isServiceRole(req)) {
    return new Response(JSON.stringify({ error: 'Unauthorized: service_role required' }), { status: 401 })
  }

  try {
    // Fetch settings
    const { data: settings, error: settingsErr } = await supabaseAdmin
      .from('sms_settings')
      .select('*')
      .eq('id', 1)
      .single()

    if (settingsErr || !settings) {
      logError(ctx, 'Failed to fetch settings')
      return new Response(JSON.stringify({ error: 'Settings not found' }), { status: 500 })
    }

    setDebugLogging(settings.debug_logging)

    if (!settings.kwtsms_username || !settings.kwtsms_password) {
      debug(ctx, 'Credentials not configured, skipping sync')
      return new Response(JSON.stringify({ skipped: true, reason: 'no_credentials' }), { status: 200 })
    }

    const results: Record<string, unknown> = {}

    // Sync balance
    try {
      log(ctx, 'Syncing balance')
      const balanceResult = await getBalance(settings.kwtsms_username, settings.kwtsms_password)
      await noteLogin(balanceResult)
      if (balanceResult.result === 'OK') {
        await supabaseAdmin.from('sms_settings').update({
          cached_balance: balanceResult.available,
          cached_purchased: balanceResult.purchased,
          balance_synced_at: new Date().toISOString(),
        }).eq('id', 1)
        results.balance = { available: balanceResult.available, purchased: balanceResult.purchased }
      } else {
        results.balance = { error: balanceResult.code }
      }
    } catch (err) {
      logError(ctx, 'Balance sync failed', { error: (err as Error).message })
      results.balance = { error: 'Balance sync failed' }
    }

    // Sync sender IDs
    try {
      log(ctx, 'Syncing sender IDs')
      const senderResult = await getSenderIds(settings.kwtsms_username, settings.kwtsms_password)
      if (senderResult.result === 'OK') {
        await supabaseAdmin.from('sms_settings').update({
          sender_ids: senderResult.senderid,
        }).eq('id', 1)
        results.senderIds = senderResult.senderid
      } else {
        results.senderIds = { error: senderResult.code }
      }
    } catch (err) {
      logError(ctx, 'Sender ID sync failed', { error: (err as Error).message })
      results.senderIds = { error: 'Sender ID sync failed' }
    }

    // Sync coverage
    try {
      log(ctx, 'Syncing coverage')
      const coverageResult = await getCoverage(settings.kwtsms_username, settings.kwtsms_password)
      if (coverageResult.result === 'OK') {
        await supabaseAdmin.from('sms_settings').update({
          coverage: coverageResult.prefixes || null,
        }).eq('id', 1)
        results.coverage = coverageResult.prefixes
      } else {
        results.coverage = { error: coverageResult.code }
      }
    } catch (err) {
      logError(ctx, 'Coverage sync failed', { error: (err as Error).message })
      results.coverage = { error: 'Coverage sync failed' }
    }

    // Release stuck processing rows: claimed (or marked for sending) more than 5 minutes ago
    const MAX_RETRIES = 3
    const fiveMinAgo = new Date(Date.now() - 5 * 60 * 1000).toISOString()
    const stale = `processed_at.lt.${fiveMinAgo},and(processed_at.is.null,created_at.lt.${fiveMinAgo})`
    const { data: stuckRows } = await supabaseAdmin
      .from('sms_queue')
      .select('id, retry_count, error_code, recipient_type')
      .eq('status', 'processing')
      .or(stale)

    let retried = 0
    let abandoned = 0
    let unknown = 0
    let notSent = 0

    for (const row of stuckRows || []) {
      const retryCount = (row.retry_count || 0) + 1
      const processedAt = new Date().toISOString()
      let values: Record<string, unknown>
      let count: () => void

      if (row.error_code === 'SENDING') {
        // The API call was started, so kwtSMS may have the message: never send it again
        values = { status: 'failed', error_code: 'UNKNOWN_OUTCOME', error_message: UNKNOWN_OUTCOME_TEXT, processed_at: processedAt }
        count = () => unknown++
      } else if (row.recipient_type === 'admin') {
        // A retried admin row would expand to every admin again
        values = {
          status: 'failed',
          error_code: 'NOT_SENT',
          error_message: 'Processing was interrupted before this admin message was sent. It was not sent.',
          processed_at: processedAt,
        }
        count = () => notSent++
      } else if (retryCount > MAX_RETRIES) {
        values = {
          status: 'failed',
          error_code: 'MAX_RETRIES',
          error_message: `Exceeded ${MAX_RETRIES} retry attempts`,
          retry_count: retryCount,
          processed_at: processedAt,
        }
        count = () => abandoned++
      } else {
        values = { status: 'pending', retry_count: retryCount }
        count = () => retried++
      }

      // Same conditions again: a running batch may have touched the row since the select
      const { data: released, error: releaseErr } = await supabaseAdmin
        .from('sms_queue')
        .update(values)
        .eq('id', row.id)
        .eq('status', 'processing')
        .or(stale)
        .select('id')
      if (releaseErr) logError(ctx, 'Failed to release stuck row', { id: row.id, error: releaseErr.message })
      else if (released?.length) count()
    }
    if (stuckRows?.length) {
      log(ctx, `Stuck rows: ${retried} retried, ${abandoned} abandoned, ${unknown} unknown outcome, ${notSent} not sent`)
    }
    results.retried = retried
    results.abandoned = abandoned
    results.unknown = unknown
    results.notSent = notSent

    log(ctx, 'Daily sync complete', results)
    return new Response(JSON.stringify({ result: 'OK', ...results }), { status: 200 })
  } catch (err) {
    logError(ctx, 'Unhandled error', { error: (err as Error).message })
    return new Response(JSON.stringify({ error: 'Internal error' }), { status: 500 })
  }
})
