-- Only the roles that need them may execute the queue functions.

REVOKE EXECUTE ON FUNCTION public.claim_pending_sms(integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_pending_sms(integer) TO service_role;

REVOKE EXECUTE ON FUNCTION public.send_sms(text, text, jsonb, text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_sms(text, text, jsonb, text, text, text, text)
    TO authenticated, service_role, supabase_auth_admin;
