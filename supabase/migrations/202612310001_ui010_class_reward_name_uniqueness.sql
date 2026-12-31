-- UI-010: Class-scoped Marketplace reward names (TEST only)
-- Existing rows remain teacher-wide (class_id IS NULL). No purchase/refund rows are rewritten.

ALTER TABLE public.marketplace_rewards
  ADD COLUMN IF NOT EXISTS class_id uuid;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'marketplace_rewards_class_id_fkey'
      AND conrelid = 'public.marketplace_rewards'::regclass
  ) THEN
    ALTER TABLE public.marketplace_rewards
      ADD CONSTRAINT marketplace_rewards_class_id_fkey
      FOREIGN KEY (class_id) REFERENCES public.classes(id) ON DELETE RESTRICT;
  END IF;
END $$;

-- Reject blank names while preserving the original display text.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'marketplace_rewards_name_nonblank'
      AND conrelid = 'public.marketplace_rewards'::regclass
  ) THEN
    ALTER TABLE public.marketplace_rewards
      ADD CONSTRAINT marketplace_rewards_name_nonblank
      CHECK (length(btrim(name)) > 0);
  END IF;
END $$;

-- A normalized name can occur only once per teacher/class.
-- NULL class_id rows are legacy teacher-wide rewards and are intentionally excluded.
CREATE UNIQUE INDEX IF NOT EXISTS marketplace_rewards_class_name_unique
  ON public.marketplace_rewards (
    teacher_id,
    class_id,
    lower(regexp_replace(btrim(name), '[[:space:]]+', ' ', 'g'))
  )
  WHERE class_id IS NOT NULL;

-- Enforce that a class-scoped reward belongs to the same teacher who owns the reward.
CREATE OR REPLACE FUNCTION public.guard_marketplace_reward_class()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.class_id IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM public.classes c
    WHERE c.id = NEW.class_id
      AND c.teacher_id = NEW.teacher_id
  ) THEN
    RAISE EXCEPTION 'Selected class does not belong to this teacher'
      USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS marketplace_rewards_class_guard ON public.marketplace_rewards;
CREATE TRIGGER marketplace_rewards_class_guard
BEFORE INSERT OR UPDATE OF class_id, teacher_id
ON public.marketplace_rewards
FOR EACH ROW
EXECUTE FUNCTION public.guard_marketplace_reward_class();

-- Keep the existing three-argument purchase RPC intact. This trigger adds a
-- class-membership check only when the purchased reward is class-scoped.
CREATE OR REPLACE FUNCTION public.guard_marketplace_purchase_class()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_reward_class_id uuid;
  v_reward_teacher_id uuid;
  v_student_class_id uuid;
BEGIN
  IF NEW.reward_id IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT r.class_id, r.teacher_id
    INTO v_reward_class_id, v_reward_teacher_id
  FROM public.marketplace_rewards r
  WHERE r.id = NEW.reward_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Marketplace reward was not found'
      USING ERRCODE = '23503';
  END IF;

  IF v_reward_teacher_id <> NEW.teacher_id THEN
    RAISE EXCEPTION 'Marketplace reward belongs to another teacher'
      USING ERRCODE = '23514';
  END IF;

  IF v_reward_class_id IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT s.class_id
    INTO v_student_class_id
  FROM public.students s
  WHERE s.id = NEW.student_id;

  IF NOT FOUND OR v_student_class_id IS DISTINCT FROM v_reward_class_id THEN
    RAISE EXCEPTION 'This reward is available only to students in its assigned class'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS purchases_reward_class_guard ON public.purchases;
CREATE TRIGGER purchases_reward_class_guard
BEFORE INSERT
ON public.purchases
FOR EACH ROW
EXECUTE FUNCTION public.guard_marketplace_purchase_class();

COMMENT ON COLUMN public.marketplace_rewards.class_id IS
  'NULL for grandfathered teacher-wide rewards; populated for new class-specific rewards.';
