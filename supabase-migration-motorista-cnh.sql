-- Adiciona dados da CNH aos registros de motoristas da frota.
-- Execute no Supabase SQL Editor após supabase-schema.sql.

alter table public.frota
  add column if not exists motorista_data_nascimento date,
  add column if not exists motorista_categoria_cnh text,
  add column if not exists motorista_validade_cnh date,
  add column if not exists motorista_numero_registro text;

insert into public.frota (
  categoria,
  motorista_nome,
  motorista_cpf,
  motorista_data_nascimento,
  motorista_categoria_cnh,
  motorista_validade_cnh,
  motorista_numero_registro
)
select
  'FROTA',
  'JOSE APARECIDO FERREIRA LOPES',
  '000.350.741-67',
  date '1981-06-22',
  'AE',
  date '2034-03-18',
  '03832069346'
where not exists (
  select 1
  from public.frota
  where motorista_cpf = '000.350.741-67'
     or motorista_nome = 'JOSE APARECIDO FERREIRA LOPES'
);
