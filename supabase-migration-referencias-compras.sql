-- MIGRAÇÃO COMPLETA: FECHAMENTOS DIÁRIOS DE COMPRAS
-- Execute este arquivo inteiro, uma única vez, no Supabase > SQL Editor.
-- A migração é idempotente e não apaga cargas nem fechamentos existentes.

create extension if not exists pgcrypto;

-- Catálogos compartilhados dos fechamentos.
create table if not exists public.referencias_unidades (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  ativo boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.referencias_produtos (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  ativo boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.referencias_distribuidores (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  ativo boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.referencias_bases (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  ativo boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists uq_referencias_unidades_nome
on public.referencias_unidades (lower(regexp_replace(trim(nome), '\s+', ' ', 'g')));
create unique index if not exists uq_referencias_produtos_nome
on public.referencias_produtos (lower(regexp_replace(trim(nome), '\s+', ' ', 'g')));
create unique index if not exists uq_referencias_distribuidores_nome
on public.referencias_distribuidores (lower(regexp_replace(trim(nome), '\s+', ' ', 'g')));
create unique index if not exists uq_referencias_bases_nome
on public.referencias_bases (lower(regexp_replace(trim(nome), '\s+', ' ', 'g')));

create table if not exists public.fechamentos_compras (
  id uuid primary key default gen_random_uuid(),
  data_referencia date not null,
  descricao text not null default '',
  created_by uuid references public.profiles (id) on delete set null,
  updated_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.referencias_compras_itens (
  id uuid primary key default gen_random_uuid(),
  fechamento_id uuid not null references public.fechamentos_compras (id) on delete cascade,
  unidade_id uuid references public.referencias_unidades (id) on delete set null,
  produto_id uuid references public.referencias_produtos (id) on delete set null,
  distribuidor_id uuid references public.referencias_distribuidores (id) on delete set null,
  base_id uuid references public.referencias_bases (id) on delete set null,
  unidade text not null,
  produto text not null,
  valor_unitario numeric(18,6) not null default 0,
  distribuidor text not null default '',
  base text not null default '',
  created_by uuid references public.profiles (id) on delete set null,
  updated_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.referencias_compras_itens
  add column if not exists unidade_id uuid references public.referencias_unidades (id) on delete set null,
  add column if not exists produto_id uuid references public.referencias_produtos (id) on delete set null,
  add column if not exists distribuidor_id uuid references public.referencias_distribuidores (id) on delete set null,
  add column if not exists base_id uuid references public.referencias_bases (id) on delete set null;

create or replace function public.normalize_fechamento_referencia_key(value text)
returns text
language sql
immutable
as $$
  select lower(regexp_replace(trim(coalesce(value, '')), '\s+', ' ', 'g'));
$$;

create unique index if not exists uq_referencias_compras_itens_chave
on public.referencias_compras_itens (
  fechamento_id,
  public.normalize_fechamento_referencia_key(unidade),
  public.normalize_fechamento_referencia_key(produto)
);

-- Compatibilidade com instalações anteriores que já criaram esta tabela.
create table if not exists public.referencias_compras (
  id uuid primary key default gen_random_uuid(),
  unidade text not null,
  produto text not null,
  valor_unitario numeric(18,6) not null default 0,
  distribuidor text not null default '',
  base text not null default '',
  ativo boolean not null default true,
  created_by uuid references public.profiles (id) on delete set null,
  updated_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.set_referencias_compras_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_fechamentos_compras_updated_at on public.fechamentos_compras;
create trigger trg_fechamentos_compras_updated_at
before update on public.fechamentos_compras
for each row execute function public.set_referencias_compras_updated_at();

drop trigger if exists trg_referencias_compras_itens_updated_at on public.referencias_compras_itens;
create trigger trg_referencias_compras_itens_updated_at
before update on public.referencias_compras_itens
for each row execute function public.set_referencias_compras_updated_at();

-- RLS: leitura para membros ativos; alterações somente para administradores.
alter table public.referencias_unidades enable row level security;
alter table public.referencias_produtos enable row level security;
alter table public.referencias_distribuidores enable row level security;
alter table public.referencias_bases enable row level security;
alter table public.fechamentos_compras enable row level security;
alter table public.referencias_compras_itens enable row level security;
alter table public.referencias_compras enable row level security;

drop policy if exists referencias_unidades_select_members on public.referencias_unidades;
create policy referencias_unidades_select_members on public.referencias_unidades
for select using (public.is_active_member());
drop policy if exists referencias_unidades_write_admin on public.referencias_unidades;
create policy referencias_unidades_write_admin on public.referencias_unidades
for all using (public.is_admin_user()) with check (public.is_admin_user());

drop policy if exists referencias_produtos_select_members on public.referencias_produtos;
create policy referencias_produtos_select_members on public.referencias_produtos
for select using (public.is_active_member());
drop policy if exists referencias_produtos_write_admin on public.referencias_produtos;
create policy referencias_produtos_write_admin on public.referencias_produtos
for all using (public.is_admin_user()) with check (public.is_admin_user());

drop policy if exists referencias_distribuidores_select_members on public.referencias_distribuidores;
create policy referencias_distribuidores_select_members on public.referencias_distribuidores
for select using (public.is_active_member());
drop policy if exists referencias_distribuidores_write_admin on public.referencias_distribuidores;
create policy referencias_distribuidores_write_admin on public.referencias_distribuidores
for all using (public.is_admin_user()) with check (public.is_admin_user());

drop policy if exists referencias_bases_select_members on public.referencias_bases;
create policy referencias_bases_select_members on public.referencias_bases
for select using (public.is_active_member());
drop policy if exists referencias_bases_write_admin on public.referencias_bases;
create policy referencias_bases_write_admin on public.referencias_bases
for all using (public.is_admin_user()) with check (public.is_admin_user());

drop policy if exists fechamentos_compras_select_members on public.fechamentos_compras;
create policy fechamentos_compras_select_members on public.fechamentos_compras
for select using (public.is_active_member());
drop policy if exists fechamentos_compras_write_admin on public.fechamentos_compras;
create policy fechamentos_compras_write_admin on public.fechamentos_compras
for all using (public.is_admin_user()) with check (public.is_admin_user());

drop policy if exists referencias_compras_itens_select_members on public.referencias_compras_itens;
create policy referencias_compras_itens_select_members on public.referencias_compras_itens
for select using (public.is_active_member());
drop policy if exists referencias_compras_itens_write_admin on public.referencias_compras_itens;
create policy referencias_compras_itens_write_admin on public.referencias_compras_itens
for all using (public.is_admin_user()) with check (public.is_admin_user());

drop policy if exists referencias_compras_select_members on public.referencias_compras;
create policy referencias_compras_select_members on public.referencias_compras
for select using (public.is_active_member());
drop policy if exists referencias_compras_write_admin on public.referencias_compras;
create policy referencias_compras_write_admin on public.referencias_compras
for all using (public.is_admin_user()) with check (public.is_admin_user());

-- Migra a tabela antiga para fechamentos históricos, sem apagar os registros antigos.
do $$
declare
  legacy_date date;
  target_fechamento uuid;
begin
  for legacy_date in
    select distinct date(created_at)
    from public.referencias_compras
    where ativo = true
  loop
    select id into target_fechamento
    from public.fechamentos_compras
    where data_referencia = legacy_date
      and descricao = 'Referências migradas'
    order by created_at
    limit 1;

    if target_fechamento is null then
      insert into public.fechamentos_compras (data_referencia, descricao)
      values (legacy_date, 'Referências migradas')
      returning id into target_fechamento;
    end if;

    insert into public.referencias_compras_itens
      (fechamento_id, unidade, produto, valor_unitario, distribuidor, base)
    select target_fechamento, r.unidade, r.produto, r.valor_unitario, r.distribuidor, r.base
    from public.referencias_compras r
    where r.ativo = true
      and date(r.created_at) = legacy_date
      and not exists (
        select 1
        from public.referencias_compras_itens i
        where i.fechamento_id = target_fechamento
          and public.normalize_fechamento_referencia_key(i.unidade) =
              public.normalize_fechamento_referencia_key(r.unidade)
          and public.normalize_fechamento_referencia_key(i.produto) =
              public.normalize_fechamento_referencia_key(r.produto)
      );
  end loop;
end $$;

-- Solicita ao PostgREST que recarregue o schema sem aguardar reinício.
notify pgrst, 'reload schema';

-- Verificação final no resultado do SQL Editor.
select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in (
    'fechamentos_compras',
    'referencias_compras_itens',
    'referencias_unidades',
    'referencias_produtos',
    'referencias_distribuidores',
    'referencias_bases'
  )
order by table_name;
