-- FILE:      supabase/migrations/012_decimal_credits.sql
-- CREATED:   2026-12-03 22:06 +03
-- TASK:      #2172
-- WHAT:      Credit columns integer -> numeric(12,4) so decimal credits (e.g. 1.5) are kept.
-- WHY:       The kwtSMS API may return decimal points-charged, balance-after, available and purchased.
--            An integer column rejects them and the send log row (and the trigger copy into
--            sms_settings.cached_balance) would fail. Existing integer values convert unchanged.
-- USAGE:     supabase db push (customer runs it once after upgrading).

-- 2026-12-03 22:06 +03: sms_settings cached credit columns (001), #2172
ALTER TABLE public.sms_settings
    ALTER COLUMN cached_balance TYPE numeric(12,4),
    ALTER COLUMN cached_purchased TYPE numeric(12,4);

-- 2026-12-03 22:06 +03: sms_queue result columns (003), #2172
ALTER TABLE public.sms_queue
    ALTER COLUMN points_charged TYPE numeric(12,4),
    ALTER COLUMN balance_after TYPE numeric(12,4);

-- 2026-12-03 22:06 +03: sms_log result columns (004), #2172
ALTER TABLE public.sms_log
    ALTER COLUMN points_charged TYPE numeric(12,4),
    ALTER COLUMN balance_after TYPE numeric(12,4);
