-- True while kwtSMS refuses the saved login; the dashboard shows a notice.

ALTER TABLE public.sms_settings
    ADD COLUMN IF NOT EXISTS login_refused boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.sms_settings.login_refused IS 'True while kwtSMS refuses the saved API username or API password (ERR003). Set by the functions.';
