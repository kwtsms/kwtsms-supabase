// Default configuration values and constants
// Related: sms-admin/index.ts, 010_seed_defaults.sql

export const DEFAULTS = {
  SENDER_ID: 'KWT-SMS',
  COUNTRY_CODE: '965',
  TEST_MODE: true,
  GATEWAY_ENABLED: false,
  DEBUG_LOGGING: false,
} as const

export const KWTSMS_API_BASE = 'https://www.kwtsms.com/API'

// User-Agent sent on every kwtSMS call: integration name and version only, no personal data.
// Keep equal to the latest release tag.
export const USER_AGENT = 'kwtsms-supabase/1.2.2'

// Recorded when a send request got no usable answer: kwtSMS may have accepted it, so it is never resent
export const UNKNOWN_OUTCOME_TEXT =
  'No answer from kwtSMS. The message may have been sent: check the kwtSMS archive before sending it again.'

export const ENDPOINTS = {
  SEND: `${KWTSMS_API_BASE}/send/`,
  BALANCE: `${KWTSMS_API_BASE}/balance/`,
  SENDERID: `${KWTSMS_API_BASE}/senderid/`,
  COVERAGE: `${KWTSMS_API_BASE}/coverage/`,
  VALIDATE: `${KWTSMS_API_BASE}/validate/`,
  STATUS: `${KWTSMS_API_BASE}/status/`,
} as const
