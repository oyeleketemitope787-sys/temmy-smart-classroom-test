-- UI-007: Use global Aggregate Points throughout Leadership.
-- TEST environment migration. Does not modify point transactions or student balances.

CREATE OR REPLACE FUNCTION public.teacher_get_class_period_student_scores(p_period_id uuid)
RETURNS TABLE(
  student_id uuid,
  first_name text,
  last_name text,
  is_active boolean,
  is_current_class_member boolean,
  aggregate_points bigint,
  period_rank bigint,
  first_period_award_at timestamp with time zone
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_teacher_id uuid := auth.uid();
  v_class_id uuid;
BEGIN
  IF v_teacher_id IS NULL THEN
    RAISE EXCEPTION 'Teacher authentication is required.';
  END IF;

  SELECT p.class_id
    INTO v_class_id
  FROM public.class_academic_periods AS p
  JOIN public.classes AS c ON c.id = p.class_id
  WHERE p.id = p_period_id
    AND c.teacher_id = v_teacher_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'The academic period was not found in this teacher''s classes.';
  END IF;

  RETURN QUERY
  WITH candidates AS (
    SELECT
      s.id AS student_id,
      s.first_name,
      s.last_name,
      s.active AS is_active,
      (s.class_id = v_class_id) AS is_current_class_member,
      COALESCE(accounts.aggregate_points, 0)::bigint AS aggregate_points,
      first_event.created_at AS first_period_award_at,
      first_event.point_transaction_id AS first_period_award_transaction_id
    FROM public.students AS s
    LEFT JOIN public.student_point_accounts AS accounts
      ON accounts.student_id = s.id
    LEFT JOIN LATERAL (
      SELECT e.created_at, e.point_transaction_id
      FROM public.class_period_point_events AS e
      WHERE e.academic_period_id = p_period_id
        AND e.student_id = s.id
        AND e.aggregate_delta > 0
      ORDER BY e.created_at, e.point_transaction_id
      LIMIT 1
    ) AS first_event ON TRUE
    WHERE s.class_id = v_class_id
       OR EXISTS (
         SELECT 1
         FROM public.class_period_student_aggregate_points AS period_points
         WHERE period_points.academic_period_id = p_period_id
           AND period_points.student_id = s.id
       )
  ),
  ranked AS (
    SELECT
      candidates.*,
      ROW_NUMBER() OVER (
        ORDER BY
          candidates.aggregate_points DESC,
          candidates.first_period_award_at ASC NULLS LAST,
          candidates.first_period_award_transaction_id ASC NULLS LAST,
          candidates.first_name ASC,
          candidates.last_name ASC NULLS LAST,
          candidates.student_id ASC
      ) AS period_rank
    FROM candidates
  )
  SELECT
    ranked.student_id,
    ranked.first_name,
    ranked.last_name,
    ranked.is_active,
    ranked.is_current_class_member,
    ranked.aggregate_points,
    ranked.period_rank,
    ranked.first_period_award_at
  FROM ranked
  ORDER BY ranked.period_rank;
END;
$function$;

CREATE OR REPLACE FUNCTION public.teacher_get_period_leadership_summary(p_period_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_teacher_id uuid := auth.uid();
  v_class_id uuid;
  v_period jsonb;
  v_roles jsonb;
  v_students jsonb;
  v_appointments jsonb;
  v_audit jsonb;
BEGIN
  IF v_teacher_id IS NULL THEN
    RAISE EXCEPTION 'Teacher authentication is required.';
  END IF;

  SELECT
    p.class_id,
    jsonb_build_object(
      'id', p.id,
      'class_id', p.class_id,
      'name', p.name,
      'start_date', p.start_date,
      'end_date', p.end_date,
      'is_active', p.is_active
    )
  INTO v_class_id, v_period
  FROM public.class_academic_periods AS p
  JOIN public.classes AS c ON c.id = p.class_id
  WHERE p.id = p_period_id
    AND c.teacher_id = v_teacher_id
    AND c.active IS TRUE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'The academic period was not found in this teacher''s active classes.';
  END IF;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'role_key', r.role_key,
        'title', r.title,
        'current_holder',
          CASE WHEN holder.appointment_id IS NULL THEN NULL
          ELSE jsonb_build_object(
            'appointment_id', holder.appointment_id,
            'student_id', holder.student_id,
            'first_name', holder.first_name,
            'last_name', holder.last_name,
            'aggregate_points', holder.aggregate_points,
            'appointed_at', holder.appointed_at
          ) END
      )
      ORDER BY r.role_key
    ),
    '[]'::jsonb
  )
  INTO v_roles
  FROM public.class_period_leadership_roles AS r
  LEFT JOIN LATERAL (
    SELECT
      a.id AS appointment_id,
      a.student_id,
      s.first_name,
      s.last_name,
      COALESCE(accounts.aggregate_points, 0)::bigint AS aggregate_points,
      a.appointed_at
    FROM public.student_leadership_appointments AS a
    JOIN public.students AS s ON s.id = a.student_id
    LEFT JOIN public.student_point_accounts AS accounts
      ON accounts.student_id = a.student_id
    WHERE a.academic_period_id = p_period_id
      AND a.role_key = r.role_key
      AND a.ended_at IS NULL
    LIMIT 1
  ) AS holder ON TRUE
  WHERE r.academic_period_id = p_period_id;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'period_rank', ranked.period_rank,
        'student_id', ranked.student_id,
        'first_name', ranked.first_name,
        'last_name', ranked.last_name,
        'is_active', ranked.is_active,
        'is_current_class_member', ranked.is_current_class_member,
        'aggregate_points', ranked.aggregate_points,
        'first_period_award_at', ranked.first_period_award_at,
        'current_role_key', active_leadership_role.role_key,
        'current_role_title', active_leadership_role.role_title
      )
      ORDER BY ranked.period_rank
    ),
    '[]'::jsonb
  )
  INTO v_students
  FROM public.teacher_get_class_period_student_scores(p_period_id) AS ranked
  LEFT JOIN LATERAL (
    SELECT a.role_key, a.role_title_snapshot AS role_title
    FROM public.student_leadership_appointments AS a
    WHERE a.academic_period_id = p_period_id
      AND a.student_id = ranked.student_id
      AND a.ended_at IS NULL
    LIMIT 1
  ) AS active_leadership_role ON TRUE;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'appointment_id', a.id,
        'student_id', a.student_id,
        'first_name', s.first_name,
        'last_name', s.last_name,
        'role_key', a.role_key,
        'role_title', a.role_title_snapshot,
        'appointed_by', a.appointed_by,
        'appointed_at', a.appointed_at,
        'appointment_reason', a.appointment_reason,
        'ended_by', a.ended_by,
        'ended_at', a.ended_at,
        'end_reason', a.end_reason
      )
      ORDER BY a.appointed_at DESC, a.id DESC
    ),
    '[]'::jsonb
  )
  INTO v_appointments
  FROM public.student_leadership_appointments AS a
  JOIN public.students AS s ON s.id = a.student_id
  WHERE a.academic_period_id = p_period_id;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', a.id,
        'event_type', a.event_type,
        'student_id', a.student_id,
        'related_record_id', a.related_record_id,
        'reason', a.reason,
        'before_data', a.before_data,
        'after_data', a.after_data,
        'actor_teacher_id', a.actor_teacher_id,
        'created_at', a.created_at
      )
      ORDER BY a.created_at DESC, a.id DESC
    ),
    '[]'::jsonb
  )
  INTO v_audit
  FROM (
    SELECT *
    FROM public.class_period_audit_events
    WHERE academic_period_id = p_period_id
    ORDER BY created_at DESC, id DESC
    LIMIT 100
  ) AS a;

  RETURN jsonb_build_object(
    'period', v_period,
    'roles', COALESCE(v_roles, '[]'::jsonb),
    'students', COALESCE(v_students, '[]'::jsonb),
    'appointments', COALESCE(v_appointments, '[]'::jsonb),
    'audit_events', COALESCE(v_audit, '[]'::jsonb)
  );
END;
$function$;
