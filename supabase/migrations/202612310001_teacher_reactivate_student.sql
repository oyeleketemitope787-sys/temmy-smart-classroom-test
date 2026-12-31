-- UI-006: atomic teacher-authorised student reactivation.
-- Review and apply only in the TEST Supabase project after code review.

CREATE OR REPLACE FUNCTION public.teacher_reactivate_student(
    p_student_id uuid,
    p_credential_action text
)
RETURNS TABLE (
    student_id uuid,
    access_code text,
    credential_action text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_teacher_id uuid := auth.uid();
    v_class_id uuid;
    v_existing_code record;
    v_new_code record;
    v_access_code text;
BEGIN
    IF v_teacher_id IS NULL THEN
        RAISE EXCEPTION 'Teacher authentication required';
    END IF;

    IF p_credential_action IS NULL OR p_credential_action NOT IN ('retain', 'regenerate') THEN
        RAISE EXCEPTION 'Choose whether to retain or regenerate the student access code';
    END IF;

    -- Resolve the class, then lock it before the student.
    SELECT s.class_id
      INTO v_class_id
      FROM public.students AS s
     WHERE s.id = p_student_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student record is unavailable';
    END IF;

    PERFORM 1
      FROM public.classes AS c
     WHERE c.id = v_class_id
       AND c.teacher_id = v_teacher_id
       AND c.active = true
     FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student does not belong to an active class owned by the signed-in teacher';
    END IF;

    PERFORM 1
      FROM public.students AS s
     WHERE s.id = p_student_id
       AND s.class_id = v_class_id
       AND s.active = false
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student is not inactive or no longer belongs to the validated class';
    END IF;

    -- Invalidate every previous session before reactivation. This is
    -- deliberately explicit because student.active changes do not fire
    -- the student_access credential-change trigger.
    UPDATE public.student_portal_sessions AS ps
       SET revoked_at = COALESCE(ps.revoked_at, clock_timestamp())
     WHERE ps.student_id = p_student_id
       AND ps.revoked_at IS NULL;

    -- Reactivation and credential handling remain in one transaction.
    UPDATE public.students AS s
       SET active = true
     WHERE s.id = p_student_id
       AND s.class_id = v_class_id
       AND s.active = false;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student reactivation could not be completed';
    END IF;

    IF p_credential_action = 'retain' THEN
        SELECT *
          INTO v_existing_code
          FROM public.get_student_access_code(p_student_id);

        IF NOT FOUND
           OR v_existing_code.recoverable IS DISTINCT FROM true
           OR v_existing_code.access_code IS NULL
        THEN
            RAISE EXCEPTION 'The existing access code cannot be safely recovered. Choose Generate a new access code.';
        END IF;

        IF NOT EXISTS (
            SELECT 1
              FROM public.student_access AS sa
             WHERE sa.student_id = p_student_id
               AND sa.active = true
               AND sa.expires_at > clock_timestamp()
        ) THEN
            RAISE EXCEPTION 'The existing access code is inactive or expired. Choose Generate a new access code.';
        END IF;

        v_access_code := v_existing_code.access_code;
    ELSE
        SELECT *
          INTO v_new_code
          FROM public.regenerate_student_access_code(p_student_id);

        IF NOT FOUND OR v_new_code.access_code IS NULL THEN
            RAISE EXCEPTION 'A replacement student access code could not be generated';
        END IF;

        v_access_code := v_new_code.access_code;
    END IF;

    RETURN QUERY
    SELECT p_student_id, v_access_code, p_credential_action;
END;
$function$;

REVOKE ALL ON FUNCTION public.teacher_reactivate_student(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.teacher_reactivate_student(uuid, text) TO authenticated;
