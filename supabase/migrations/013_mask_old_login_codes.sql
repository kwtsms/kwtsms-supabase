-- Mask login codes kept in the message text of rows written by earlier versions.
-- Finished rows only: a message still waiting to be sent is left as it is. Safe to run again.

UPDATE public.sms_queue
SET message = regexp_replace(message, '[0-9]{4,10}', '***', 'g')
WHERE template_slug = 'auth_otp'
  AND status IN ('sent', 'failed', 'skipped')
  AND message ~ '[0-9]{4,10}';

UPDATE public.sms_log
SET message = regexp_replace(message, '[0-9]{4,10}', '***', 'g')
WHERE template_slug = 'auth_otp'
  AND message ~ '[0-9]{4,10}';
