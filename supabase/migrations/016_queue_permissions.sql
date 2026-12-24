-- Only service_role and admins may queue messages. Database triggers you write keep working, and so
-- does server code that runs as the database owner.
-- An admin here is a signed-in user with app_metadata.kwtsms_admin = true.

ALTER TABLE public.sms_settings
    ADD COLUMN IF NOT EXISTS allow_user_send boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.sms_settings.allow_user_send IS 'When true, any signed-in user (not an anonymous sign-in) may queue messages to customers. Off by default.';

CREATE OR REPLACE FUNCTION public.sms_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
    SELECT coalesce(auth.jwt() -> 'app_metadata' -> 'kwtsms_admin' = 'true'::jsonb, false);
$$;

-- SECURITY DEFINER: signed-in users cannot read sms_settings themselves
CREATE OR REPLACE FUNCTION public.sms_user_send_allowed()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT coalesce((SELECT allow_user_send FROM public.sms_settings WHERE id = 1), false);
$$;

REVOKE EXECUTE ON FUNCTION public.sms_is_admin() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.sms_user_send_allowed() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sms_is_admin() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.sms_user_send_allowed() TO authenticated, service_role;

-- One rule for direct inserts and for send_sms(). pg_trigger_depth() > 0 means a trigger in the
-- database is queuing the message.
DROP POLICY IF EXISTS "sms_queue_insert_authenticated" ON public.sms_queue;
CREATE POLICY "sms_queue_insert_authenticated"
    ON public.sms_queue
    FOR INSERT
    TO authenticated
    WITH CHECK (
        pg_trigger_depth() > 0
        OR (
            status IN ('pending', 'failed')
            AND (
                public.sms_is_admin()
                OR (
                    recipient_type = 'customer' AND public.sms_user_send_allowed()
                    -- Anonymous sign-ins use the authenticated role too, and need no account
                    AND (auth.jwt() -> 'is_anonymous') IS DISTINCT FROM 'true'::jsonb
                )
            )
        )
    );

-- Triggers on auth.users run as this role
DROP POLICY IF EXISTS "sms_queue_insert_auth_admin" ON public.sms_queue;
CREATE POLICY "sms_queue_insert_auth_admin"
    ON public.sms_queue
    FOR INSERT
    TO supabase_auth_admin
    WITH CHECK (true);

-- send_sms() now runs with the caller's rights, so the policy above applies to it.
-- The id is made here because the caller may not read the row back.
CREATE OR REPLACE FUNCTION public.send_sms(
    p_phone text,
    p_template_slug text DEFAULT NULL,
    p_variables jsonb DEFAULT NULL,
    p_language text DEFAULT 'en',
    p_recipient_type text DEFAULT 'customer',
    p_sender_id text DEFAULT NULL,
    p_message text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    new_id uuid := gen_random_uuid();
BEGIN
    -- Validate language
    IF p_language NOT IN ('en', 'ar') THEN
        RAISE EXCEPTION 'Invalid language: %. Must be en or ar.', p_language;
    END IF;

    -- Validate recipient_type
    IF p_recipient_type NOT IN ('customer', 'admin') THEN
        RAISE EXCEPTION 'Invalid recipient_type: %. Must be customer or admin.', p_recipient_type;
    END IF;

    -- Validate phone is provided
    IF p_phone IS NULL OR trim(p_phone) = '' THEN
        RAISE EXCEPTION 'Phone number is required';
    END IF;

    -- Validate that either message or template is provided
    IF p_message IS NULL AND p_template_slug IS NULL THEN
        RAISE EXCEPTION 'Either message or template_slug is required';
    END IF;

    INSERT INTO public.sms_queue (
        id, phone, template_slug, variables, language,
        recipient_type, sender_id, message
    ) VALUES (
        new_id, p_phone, p_template_slug, p_variables, p_language,
        p_recipient_type, p_sender_id, p_message
    );

    RETURN new_id;
END;
$$;
