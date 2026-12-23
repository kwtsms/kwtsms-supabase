-- Rows that are already finished when inserted (login codes from the Auth hook, invalid numbers)
-- are copied to sms_log too, not only rows that finish through an update.

CREATE OR REPLACE FUNCTION public.sms_queue_after_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    -- Only act when a row reaches a finished state
    IF NEW.status NOT IN ('sent', 'failed', 'skipped') THEN
        RETURN NEW;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF OLD.status = NEW.status THEN
            RETURN NEW;
        END IF;
    END IF;

    -- Copy to sms_log
    INSERT INTO public.sms_log (
        queue_id, phone, phone_normalized, message, template_slug,
        variables, sender_id, recipient_type, status, error_code,
        error_message, msg_id, points_charged, balance_after,
        api_response, created_at, processed_at
    ) VALUES (
        NEW.id, NEW.phone, NEW.phone_normalized, NEW.message, NEW.template_slug,
        NEW.variables, NEW.sender_id, NEW.recipient_type, NEW.status, NEW.error_code,
        NEW.error_message, NEW.msg_id, NEW.points_charged, NEW.balance_after,
        NEW.api_response, NEW.created_at, NEW.processed_at
    )
    ON CONFLICT (queue_id) DO NOTHING;

    -- Update cached balance if sent successfully
    IF NEW.status = 'sent' AND NEW.balance_after IS NOT NULL THEN
        UPDATE public.sms_settings
        SET cached_balance = NEW.balance_after,
            updated_at = now()
        WHERE id = 1;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sms_queue_after_insert ON public.sms_queue;
CREATE TRIGGER trg_sms_queue_after_insert
    AFTER INSERT ON public.sms_queue
    FOR EACH ROW
    EXECUTE FUNCTION public.sms_queue_after_update();
