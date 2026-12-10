-- Controle de multas da frota WK. Execute no Supabase SQL Editor depois do schema e policies atuais.
-- Requer public.is_active_member() já existente, criada por supabase-policies.sql.
create table if not exists public.fleet_vehicles (
  id uuid primary key default gen_random_uuid(),
  plate text not null unique,
  category text not null check (category in ('CAVALO', 'CARRETA')),
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null default auth.uid()
);

create table if not exists public.fleet_fine_verifications (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.fleet_vehicles (id) on delete cascade,
  verified_on date not null,
  no_fines_found boolean not null default false,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null default auth.uid()
);

alter table public.fleet_fine_verifications
  add column if not exists no_fines_found boolean not null default false;

create table if not exists public.fleet_traffic_fines (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.fleet_vehicles (id) on delete cascade,
  citation_number text not null,
  infraction_date date not null,
  description text not null,
  amount numeric(12,2) not null check (amount > 0),
  due_date date not null,
  pdf_path text,
  notes text not null default '',
  status text not null default 'Pendente' check (status in (
    'Pendente', 'Aguardando solicitação ao Financeiro',
    'Pagamento solicitado ao Financeiro', 'Pago'
  )),
  requested_at timestamptz,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null default auth.uid(),
  updated_at timestamptz not null default now()
);

create table if not exists public.fleet_fine_status_history (
  id uuid primary key default gen_random_uuid(),
  fine_id uuid not null references public.fleet_traffic_fines (id) on delete cascade,
  old_status text,
  new_status text not null,
  changed_at timestamptz not null default now(),
  changed_by uuid references auth.users (id) on delete set null default auth.uid()
);

create index if not exists fleet_verifications_vehicle_date_idx
  on public.fleet_fine_verifications (vehicle_id, verified_on desc);
create index if not exists fleet_fines_vehicle_due_idx
  on public.fleet_traffic_fines (vehicle_id, due_date);
create index if not exists fleet_fines_status_due_idx
  on public.fleet_traffic_fines (status, due_date);
create index if not exists fleet_fine_history_fine_date_idx
  on public.fleet_fine_status_history (fine_id, changed_at desc);

insert into public.fleet_vehicles (plate, category) values
  ('RCK-5F30', 'CAVALO'), ('RBQ-7E73', 'CAVALO'), ('PRO-8I71', 'CAVALO'),
  ('RCK-5C30', 'CAVALO'), ('SDB-5F30', 'CAVALO'), ('SCP-5D12', 'CAVALO'),
  ('SDA-5F30', 'CAVALO'), ('SDC-5F30', 'CAVALO'), ('SDD-5F30', 'CAVALO'),
  ('SDE-5F30', 'CAVALO'), ('RCG-1D87', 'CAVALO'),
  ('RCD-9D02', 'CARRETA'), ('PRT-0J42', 'CARRETA'), ('PRX-6657', 'CARRETA'),
  ('QTN-0G26', 'CARRETA'), ('CUB-3J83', 'CARRETA'), ('RCL-1H98', 'CARRETA'),
  ('PRA-7H19', 'CARRETA'), ('RCL-1I48', 'CARRETA'), ('SDL-7B43', 'CARRETA'),
  ('RCD-9D12', 'CARRETA'), ('PRX-6607', 'CARRETA'), ('PRF-8C17', 'CARRETA'),
  ('RCL-1I38', 'CARRETA'), ('PRA-8I19', 'CARRETA'), ('RCL-1I78', 'CARRETA'),
  ('SDL-7D43', 'CARRETA')
on conflict (plate) do update set category = excluded.category;

do $$
declare
  horse_count integer;
  trailer_count integer;
begin
  select count(*) filter (where category = 'CAVALO'),
         count(*) filter (where category = 'CARRETA')
    into horse_count, trailer_count
  from public.fleet_vehicles
  where plate in (
    'RCK-5F30', 'RBQ-7E73', 'PRO-8I71', 'RCK-5C30', 'SDB-5F30', 'SCP-5D12',
    'SDA-5F30', 'SDC-5F30', 'SDD-5F30', 'SDE-5F30', 'RCG-1D87',
    'RCD-9D02', 'PRT-0J42', 'PRX-6657', 'QTN-0G26', 'CUB-3J83', 'RCL-1H98',
    'PRA-7H19', 'RCL-1I48', 'SDL-7B43', 'RCD-9D12', 'PRX-6607', 'PRF-8C17',
    'RCL-1I38', 'PRA-8I19', 'RCL-1I78', 'SDL-7D43'
  );
  if horse_count <> 11 or trailer_count <> 16 then
    raise exception 'Seed incompleto da frota: % cavalos e % carretas; esperado 11 e 16.', horse_count, trailer_count;
  end if;
end;
$$;

alter table public.fleet_vehicles enable row level security;
alter table public.fleet_fine_verifications enable row level security;
alter table public.fleet_traffic_fines enable row level security;
alter table public.fleet_fine_status_history enable row level security;

drop policy if exists fleet_vehicles_members_access on public.fleet_vehicles;
drop policy if exists fleet_vehicles_members_read on public.fleet_vehicles;
create policy fleet_vehicles_members_read on public.fleet_vehicles
  for select using (public.is_active_member());
drop policy if exists fleet_vehicles_members_insert on public.fleet_vehicles;
create policy fleet_vehicles_members_insert on public.fleet_vehicles
  for insert with check (public.is_active_member());
drop policy if exists fleet_vehicles_members_update on public.fleet_vehicles;
create policy fleet_vehicles_members_update on public.fleet_vehicles
  for update using (public.is_active_member()) with check (public.is_active_member());
drop policy if exists fleet_verifications_members_access on public.fleet_fine_verifications;
drop policy if exists fleet_verifications_members_read on public.fleet_fine_verifications;
create policy fleet_verifications_members_read on public.fleet_fine_verifications
  for select using (public.is_active_member());
drop policy if exists fleet_verifications_members_insert on public.fleet_fine_verifications;
create policy fleet_verifications_members_insert on public.fleet_fine_verifications
  for insert with check (public.is_active_member());
drop policy if exists fleet_fines_members_access on public.fleet_traffic_fines;
drop policy if exists fleet_fines_members_read on public.fleet_traffic_fines;
create policy fleet_fines_members_read on public.fleet_traffic_fines
  for select using (public.is_active_member());
drop policy if exists fleet_fines_members_insert on public.fleet_traffic_fines;
create policy fleet_fines_members_insert on public.fleet_traffic_fines
  for insert with check (public.is_active_member());
drop policy if exists fleet_fines_members_update on public.fleet_traffic_fines;
create policy fleet_fines_members_update on public.fleet_traffic_fines
  for update using (public.is_active_member()) with check (public.is_active_member());
drop policy if exists fleet_fine_history_members_read on public.fleet_fine_status_history;
create policy fleet_fine_history_members_read on public.fleet_fine_status_history
  for select using (public.is_active_member());

grant select, insert, update on public.fleet_vehicles to authenticated;
grant select, insert on public.fleet_fine_verifications to authenticated;
grant select, insert, update on public.fleet_traffic_fines to authenticated;
grant select on public.fleet_fine_status_history to authenticated;

create or replace function public.set_fleet_fine_updated_at()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'UPDATE' then
    new.updated_at = now();
    if new.status is distinct from old.status then
      if new.status = 'Pagamento solicitado ao Financeiro' then
        new.requested_at = now();
      elsif new.status = 'Pago' then
        new.paid_at = now();
      end if;
    end if;
  elsif new.status = 'Pagamento solicitado ao Financeiro' then
    new.requested_at = coalesce(new.requested_at, now());
  elsif new.status = 'Pago' then
    new.paid_at = coalesce(new.paid_at, now());
  end if;
  return new;
end;
$$;

create or replace function public.log_fleet_fine_status_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.fleet_fine_status_history (fine_id, old_status, new_status, changed_by)
    values (new.id, null, new.status, auth.uid());
  elsif new.status is distinct from old.status then
    insert into public.fleet_fine_status_history (fine_id, old_status, new_status, changed_by)
    values (new.id, old.status, new.status, auth.uid());
  end if;
  return new;
end;
$$;

drop trigger if exists fleet_fine_updated_at on public.fleet_traffic_fines;
create trigger fleet_fine_updated_at
before insert or update on public.fleet_traffic_fines
for each row execute function public.set_fleet_fine_updated_at();

drop trigger if exists fleet_fine_status_audit on public.fleet_traffic_fines;
create trigger fleet_fine_status_audit
after insert or update of status on public.fleet_traffic_fines
for each row execute function public.log_fleet_fine_status_change();

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fleet-fine-pdfs', 'fleet-fine-pdfs', false, 26214400, array['application/pdf'])
on conflict (id) do update set public = false, file_size_limit = 26214400,
  allowed_mime_types = array['application/pdf'];

drop policy if exists fleet_fine_pdfs_members_read on storage.objects;
create policy fleet_fine_pdfs_members_read on storage.objects
  for select using (bucket_id = 'fleet-fine-pdfs' and public.is_active_member());
drop policy if exists fleet_fine_pdfs_members_insert on storage.objects;
create policy fleet_fine_pdfs_members_insert on storage.objects
  for insert with check (
    bucket_id = 'fleet-fine-pdfs' and public.is_active_member()
    and exists (select 1 from public.fleet_traffic_fines f where f.id::text = (storage.foldername(name))[1])
  );
drop policy if exists fleet_fine_pdfs_members_update on storage.objects;

notify pgrst, 'reload schema';