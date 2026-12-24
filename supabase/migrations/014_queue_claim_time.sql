-- Claiming a row records the claim time in processed_at, so a running batch is told apart from a stuck one.

CREATE OR REPLACE FUNCTION public.claim_pending_sms(batch_size integer DEFAULT 200)
RETURNS SETOF public.sms_queue
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    RETURN QUERY
    UPDATE public.sms_queue
    SET status = 'processing', processed_at = now()
    WHERE id IN (
        SELECT id FROM public.sms_queue
        WHERE status = 'pending'
        ORDER BY created_at ASC
        FOR UPDATE SKIP LOCKED
        LIMIT batch_size
    )
    RETURNING *;
END;
$$;
