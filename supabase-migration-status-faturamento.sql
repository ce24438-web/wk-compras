-- Adiciona o marcador de faturamento às cargas já cadastradas no boleto.
alter table public.cargas_boleto
  add column if not exists faturado boolean not null default false;