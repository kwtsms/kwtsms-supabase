-- Rows still 'processing' at upgrade time may already have reached kwtSMS, so they are closed and
-- never sent again. Login code digits are masked before the row is copied to sms_log.

UPDATE public.sms_queue
SET status = 'failed',
    error_code = 'UNKNOWN_OUTCOME',
    error_message = 'Processing was interrupted before the upgrade. The message may have been sent: check the kwtSMS archive before sending it again.',
    message = CASE WHEN template_slug = 'auth_otp'
        THEN regexp_replace(message, '[0-9]{4,10}', '***', 'g') ELSE message END,
    processed_at = now()
WHERE status = 'processing';
