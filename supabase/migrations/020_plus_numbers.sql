-- A number written with + or 00 keeps its own country code.
-- Related: 006_triggers.sql

CREATE OR REPLACE FUNCTION public.normalize_phone_basic(raw_phone text, country_code text DEFAULT '965')
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    cleaned text;
    has_country_code boolean;
BEGIN
    IF raw_phone IS NULL OR raw_phone = '' THEN
        RETURN NULL;
    END IF;

    cleaned := raw_phone;

    -- Convert Arabic-Indic digits (U+0660-U+0669) to Latin
    cleaned := translate(cleaned, '٠١٢٣٤٥٦٧٨٩', '0123456789');
    -- Convert Extended Arabic-Indic digits (U+06F0-U+06F9) to Latin
    cleaned := translate(cleaned, '۰۱۲۳۴۵۶۷۸۹', '0123456789');

    -- Written with + or 00: the country code is already there
    has_country_code := cleaned ~ '^[^0-9+]*([+]|00)';

    -- Strip all non-digit characters
    cleaned := regexp_replace(cleaned, '[^0-9]', '', 'g');

    -- Strip leading '00' (international prefix)
    IF cleaned LIKE '00%' THEN
        cleaned := substring(cleaned FROM 3);
    END IF;

    -- Strip leading '0' (local format)
    IF cleaned LIKE '0%' AND length(cleaned) > 1 THEN
        cleaned := substring(cleaned FROM 2);
    END IF;

    -- If number is short (likely local), prepend default country code
    -- International numbers are typically 10-15 digits including country code
    -- Local numbers are typically 7-9 digits
    IF NOT has_country_code AND length(cleaned) <= 9 AND length(cleaned) >= 7 THEN
        cleaned := country_code || cleaned;
    END IF;

    -- Basic length validation
    IF length(cleaned) < 8 OR length(cleaned) > 15 THEN
        RETURN NULL;
    END IF;

    RETURN cleaned;
END;
$$;
