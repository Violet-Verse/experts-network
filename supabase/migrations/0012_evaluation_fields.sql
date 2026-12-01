-- New contributor-record fields Melissa asked for. A few already exist
-- under different names (profession/discipline = experts.profession,
-- years in field = experts.years_experience) so those aren't duplicated
-- here. The rest map onto the existing architecture rather than being
-- bolted on as a flat grab-bag:
--
--   Primary skill, AI usage frequency, Expertise statement
--     -> new self-report columns on experts (same table profession/
--        years_experience/bio already live on).
--
--   AI assessment score
--     -> a cached column on experts, following the exact precedent
--        experts.reliability_score already set ("cached, computed from
--        expert_ratings"). The real record stays assessment_attempts;
--        this is a denormalized copy for convenient profile reads, kept
--        in sync by api/submit-assessment.ts on each passing attempt.
--
--   Research opt-in
--     -> NOT a new column. This is a consent, and this app already has
--        an append-only, audit-trailed consents table built exactly for
--        granular opt-ins (profile sharing, marketing emails). Adding a
--        plain boolean here would create a second, inconsistent way to
--        track consent. Record it as consent_type = 'research_participation'
--        in the existing public.consents table instead — no migration
--        needed, consent_type is free text.
--
--   Evaluation task ID, Evaluation score
--     -> NOT flat columns either. A contributor can do many evaluation
--        tasks over time, so this is a one-to-many child table, the same
--        shape as the existing expert_ratings table.

alter table public.experts add column if not exists primary_skill text;
alter table public.experts add column if not exists ai_usage_frequency text; -- 'daily' | 'weekly' | 'monthly' | 'rarely' | 'never' (free text, no hard constraint, same convention as compensation_unit)
alter table public.experts add column if not exists expertise_statement text; -- "what they know that AI may miss"
alter table public.experts add column if not exists ai_assessment_score integer; -- cached from assessment_attempts; see comment above

create table public.expert_evaluations (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  expert_id uuid not null references public.experts(id) on delete cascade,
  task_id text not null,
  score numeric
);

create index expert_evaluations_expert_id_idx on public.expert_evaluations (expert_id);
create index expert_evaluations_task_id_idx on public.expert_evaluations (task_id);

alter table public.expert_evaluations enable row level security;

-- Same lockdown as expert_ratings: no contributor-facing policy yet since
-- there's no UI for this table today. Service role only, until a real
-- access model (e.g. a researcher dashboard) is designed.
grant select, insert, update, delete on public.expert_evaluations to service_role;
