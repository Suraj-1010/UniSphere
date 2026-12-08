-- ============================================================================
-- UniSphere Phase 5 Migration: Student Wallet & Private Expense Tracker
-- Tables: expenses, budgets (Strictly private per student via RLS)
-- ============================================================================

-- 1. Personal Expenses table
CREATE TABLE IF NOT EXISTS public.expenses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 160),
  category TEXT NOT NULL CHECK (
    category IN (
      'food',
      'transportation',
      'accommodation',
      'shopping',
      'tuition_education',
      'other'
    )
  ),
  amount NUMERIC(12,2) NOT NULL CHECK (amount > 0 AND amount <= 10000000),
  expense_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  note TEXT CHECK (note IS NULL OR char_length(note) <= 500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_expenses_user_date
  ON public.expenses (user_id, expense_date DESC);
CREATE INDEX IF NOT EXISTS idx_expenses_user_category
  ON public.expenses (user_id, category);

DROP TRIGGER IF EXISTS trg_expenses_updated_at ON public.expenses;
CREATE TRIGGER trg_expenses_updated_at
  BEFORE UPDATE ON public.expenses
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;

-- Strict owner-only RLS: financial data is NEVER visible to other users
DROP POLICY IF EXISTS expenses_owner_all ON public.expenses;
CREATE POLICY expenses_owner_all
  ON public.expenses
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 2. Monthly Budgets table (one budget row per user + year_month, e.g. '2026-12')
CREATE TABLE IF NOT EXISTS public.budgets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  year_month TEXT NOT NULL CHECK (year_month ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
  limit_amount NUMERIC(12,2) NOT NULL CHECK (limit_amount > 0 AND limit_amount <= 10000000),
  alert_threshold_percent SMALLINT NOT NULL DEFAULT 80 CHECK (alert_threshold_percent BETWEEN 50 AND 100),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_budgets_user_month UNIQUE (user_id, year_month)
);

CREATE INDEX IF NOT EXISTS idx_budgets_user_month
  ON public.budgets (user_id, year_month);

DROP TRIGGER IF EXISTS trg_budgets_updated_at ON public.budgets;
CREATE TRIGGER trg_budgets_updated_at
  BEFORE UPDATE ON public.budgets
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.budgets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS budgets_owner_all ON public.budgets;
CREATE POLICY budgets_owner_all
  ON public.budgets
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);
