-- Brush Bomb Creator Program: sign-up table for the website form (site: creators.html).
-- DRAFT, NOT APPLIED. Review before running. Nothing here has been run on project xsrbeyputzropavdajed.
--
-- Design: insert-only for the public website.
--   * anon can INSERT a sign-up, nothing else (no select / update / delete).
--   * RLS is on, with exactly one policy: INSERT for anon, and only when both checkboxes are ticked.
--   * Christopher reads sign-ups from the Supabase dashboard (Table Editor) or with the service role.
--
-- Apply later (only after approval), e.g. Supabase dashboard > SQL Editor > paste > Run,
-- or `supabase db push` if this file is copied into the app repo's supabase/migrations/.

begin;

create table if not exists public.creator_signups (
  id                 uuid primary key default gen_random_uuid(),
  name               text not null,
  email              text not null,
  age_confirmed_18   boolean not null default false,  -- "I am 18 or older" (cash rewards are 18+ only)
  country            text not null,
  tiktok             text,
  instagram          text,
  youtube            text,
  follower_range     text,
  video_ideas        text,                            -- form: "What kind of Brush Bomb videos would you like to make?"
  agrees_to_terms    boolean not null default false,  -- required: must be true (check constraint below)
  created_at         timestamptz not null default now(),
  constraint creator_signups_name_len       check (char_length(btrim(name)) between 1 and 80),
  constraint creator_signups_email_format   check (char_length(email) between 3 and 254
                                                   and email ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'),
  constraint creator_signups_country_len    check (char_length(btrim(country)) between 1 and 60),
  constraint creator_signups_tiktok_len     check (tiktok    is null or char_length(tiktok)    <= 100),
  constraint creator_signups_instagram_len  check (instagram is null or char_length(instagram) <= 100),
  constraint creator_signups_youtube_len    check (youtube   is null or char_length(youtube)   <= 100),
  constraint creator_signups_ideas_len      check (video_ideas is null or char_length(video_ideas) <= 1000),
  constraint creator_signups_follower_range check (follower_range is null or follower_range in
                                                   ('under_1k', '1k_10k', '10k_50k', '50k_100k', '100k_plus')),
  constraint creator_signups_has_social     check (coalesce(tiktok, instagram, youtube) is not null),
  constraint creator_signups_agreed         check (agrees_to_terms = true)
);

comment on table public.creator_signups is
  'Brush Bomb Creator Program sign-ups from the website. Insert-only for anon; read via dashboard/service role.';

-- One sign-up per email address (case-insensitive). A repeat sign-up returns 409 and the form says
-- "you're already signed up".
create unique index if not exists creator_signups_email_lower_key
  on public.creator_signups (lower(email));

-- Newest first for weekly review.
create index if not exists creator_signups_created_at_idx
  on public.creator_signups (created_at desc);

-- Row Level Security: on. (Not FORCEd, so the dashboard / postgres owner can still read sign-ups for review.)
alter table public.creator_signups enable row level security;

-- Least privilege: strip the default Supabase grants, then give anon INSERT only.
revoke all on table public.creator_signups from anon, authenticated;
grant insert (name, email, age_confirmed_18, country, tiktok, instagram, youtube,
              follower_range, video_ideas, agrees_to_terms)
  on table public.creator_signups to anon;
-- (id, status and created_at are not in the column list, so the website cannot set them.)

drop policy if exists creator_signups_anon_insert on public.creator_signups;
create policy creator_signups_anon_insert
  on public.creator_signups
  for insert
  to anon
  with check (
    agrees_to_terms = true
    and char_length(btrim(name)) > 0
    and char_length(btrim(country)) > 0
  );
-- No SELECT / UPDATE / DELETE policies exist, so anon and signed-in app users cannot read or change sign-ups.

commit;

-- Optional checks after applying (run as postgres in the SQL editor):
--   select relrowsecurity, relforcerowsecurity from pg_class where oid = 'public.creator_signups'::regclass;
--   select policyname, cmd, roles from pg_policies where tablename = 'creator_signups';
--   select grantee, privilege_type from information_schema.role_table_grants where table_name = 'creator_signups';
--
-- Optional: keep the table small / tidy spam. Supabase dashboard spam protection (Cloudflare Turnstile
-- captcha on the REST API) can be added later if bots get past the honeypot.
