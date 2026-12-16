-- M9.1 draft for Supabase PostgreSQL. Not applied to any database.
begin;
create table public.staff (id uuid primary key references auth.users(id), role text not null check(role in ('owner','dealer')));
create function public.is_owner() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.staff where id=auth.uid() and role='owner') $$;
revoke all on function public.is_owner() from public;
grant execute on function public.is_owner() to authenticated;
create table public.businesses (id uuid primary key default gen_random_uuid(), name text not null, address text, website text, advice text, status text not null default 'draft' check(status in ('draft','visited','interested','followup','signed','declined')));
create table public.assignments (business_id uuid references public.businesses on delete cascade, dealer_id uuid references public.staff, share numeric(5,2) not null check(share between 0 and 100), primary key(business_id,dealer_id));
create table public.notes (id uuid primary key default gen_random_uuid(), business_id uuid not null references public.businesses on delete cascade, author_id uuid not null default auth.uid() references public.staff, body text not null, created_at timestamptz not null default now());
create table public.contracts (id uuid primary key default gen_random_uuid(), business_id uuid not null references public.businesses, tier text not null check(tier in ('PLATINUM','GOLD','STANDARD')), monthly_price numeric(12,2) not null check(monthly_price>=0), starts_on date not null, ends_on date not null check(ends_on>=starts_on), payment_verified boolean not null default false, unique(business_id,starts_on));
alter table public.staff enable row level security;
alter table public.businesses enable row level security;
alter table public.assignments enable row level security;
alter table public.notes enable row level security;
alter table public.contracts enable row level security;
create function public.assigned(b uuid) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.assignments a join public.staff s on s.id=a.dealer_id where a.business_id=b and a.dealer_id=auth.uid() and s.role='dealer') $$;
revoke all on function public.assigned(uuid) from public;
grant execute on function public.assigned(uuid) to authenticated;
create policy staff_read on public.staff for select to authenticated using(id=auth.uid() or public.is_owner());
create policy owner_business on public.businesses for all to authenticated using(public.is_owner()) with check(public.is_owner());
create policy dealer_business on public.businesses for select to authenticated using(public.assigned(id));
create policy owner_assign on public.assignments for all to authenticated using(public.is_owner()) with check(public.is_owner());
create policy team_assign on public.assignments for select to authenticated using(public.assigned(business_id));
create policy notes_read on public.notes for select to authenticated using(public.is_owner() or public.assigned(business_id));
create policy notes_insert on public.notes for insert to authenticated with check(author_id=auth.uid() and (public.is_owner() or public.assigned(business_id)));
create policy owner_contract on public.contracts for all to authenticated using(public.is_owner()) with check(public.is_owner());
create policy dealer_contract on public.contracts for select to authenticated using(public.assigned(business_id));
-- Owner bootstrap via trusted server only. No public signup role assignment.
-- Before production: enforce maximum two dealers and total shares 100 in transactional server operation; implement audited status changes, verified payment events, referral attribution, commission ledger and public sanitized listings separately. Test RLS with distinct users before applying.
commit;
