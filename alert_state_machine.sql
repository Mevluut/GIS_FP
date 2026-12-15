-- Alert lifecycle (state machine) enforced in PostgreSQL.
-- Run after 01_schema.sql.
--
--   (start) -> open -> under_review -> action_taken -> closed -> (end)
--                      under_review -> closed         (false alarm)
--                      action_taken -> under_review   (re-review)

SET search_path TO kizilbayir, public;

-- 1. Validate transitions: new alerts must start as 'open',
--    status updates must follow an allowed transition.
CREATE OR REPLACE FUNCTION alert_check_transition() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'open' THEN
            RAISE EXCEPTION 'A new alert must start as open, got %', NEW.status;
        END IF;
        RETURN NEW;
    END IF;

    IF OLD.status = NEW.status THEN
        RETURN NEW;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM (VALUES ('open',         'under_review'),
                     ('under_review', 'action_taken'),
                     ('under_review', 'closed'),
                     ('action_taken', 'closed'),
                     ('action_taken', 'under_review')) AS t(from_status, to_status)
        WHERE t.from_status = OLD.status AND t.to_status = NEW.status
    ) THEN
        RAISE EXCEPTION 'Invalid alert transition: % -> %', OLD.status, NEW.status;
    END IF;

    RETURN NEW;
END $$;

CREATE TRIGGER alert_transition_check
    BEFORE INSERT OR UPDATE OF status ON alert
    FOR EACH ROW EXECUTE FUNCTION alert_check_transition();

-- 2. Log every status change into alert_history.
--    old_status is NULL for the first record (initial -> open).
--    changed_by is the staff member assigned to the alert.
CREATE OR REPLACE FUNCTION alert_log_status() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO alert_history (alert_id, changed_by, old_status, new_status)
    VALUES (NEW.alert_id,
            NEW.staff_id,
            CASE WHEN TG_OP = 'UPDATE' THEN OLD.status END,
            NEW.status);
    RETURN NULL;
END $$;

CREATE TRIGGER alert_status_log_insert
    AFTER INSERT ON alert
    FOR EACH ROW EXECUTE FUNCTION alert_log_status();

CREATE TRIGGER alert_status_log_update
    AFTER UPDATE OF status ON alert
    FOR EACH ROW WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION alert_log_status();

-- Quick check (needs an existing alert with alert_id = 1 in status 'open'):
--   UPDATE alert SET status = 'closed' WHERE alert_id = 1;        -- fails: open -> closed
--   UPDATE alert SET status = 'under_review' WHERE alert_id = 1;  -- ok, one new row in alert_history
--   SELECT * FROM alert_history WHERE alert_id = 1 ORDER BY changed_at;
