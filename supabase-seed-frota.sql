-- Dados da frota extraidos de TABELA ATUALIZADA FROTA 22-10-2026.xlsx
-- Execute depois de supabase-schema.sql e supabase-policies.sql.
-- Insere apenas registros ausentes e preserva os demais registros da frota.

insert into public.frota (
  categoria,
  veiculo,
  carreta_1,
  carreta_2,
  motorista_nome,
  motorista_cpf
)
select
  seed.categoria,
  seed.veiculo,
  seed.carreta_1,
  seed.carreta_2,
  seed.motorista_nome,
  seed.motorista_cpf
from (values
  ('FROTA', 'RCG-1D77', 'RCK-6D47', 'RCK-6D77', 'CAIO MORENNO DA SILVA', '923.950.071-53'),
  ('FROTA', 'RCK-5F30', 'RCD-9D02', 'RCD-9D12', 'ISMAEL RODRIGUES DA SILVA', '438.404.501-87'),
  ('FROTA', 'RCG-1D97', 'SDI-4E94', 'SDI-5A54', 'EDSON RODRIGUES DA LUZ', '833.740.861-87'),
  ('FROTA', 'RCG-1D87', 'SDL-7B43', 'SDL-7D53', 'DIVINO RODRIGUES DA SILVA', '302.650.881-00'),
  ('FROTA', 'QTQ-8F17', null, null, 'GLEIDSON HUNGRIA DE LIMA', '924.342.821-72'),
  ('FROTA', 'RBQ-7E73', null, null, 'FABIANO GABRIEL DA SILVA', '015.267.621-02'),
  ('FROTA', 'PRO-8I71', 'PRT-0J42', null, null, null),
  ('FROTA', 'RCK-5C30', 'PRX-6657', 'PRX-6607', 'JOSE MIGUEL FREITAS DE SOUSA FILHO', '001.121.921-14'),
  ('FROTA', 'SDB-5F30', 'QTN-0G26', 'PRF-8C17', 'OTEMAR BORGES GONÇALVES', '470.033.911-04'),
  ('FROTA', 'SCP-5D12', null, null, 'MARCIO DENIS DA SILVA', '711.178.571-15'),
  ('FROTA', 'SDA-5F30', 'CUB-3J83', null, 'VALDEMIR RODRIGUES DOS SANTOS', '806.109.001-53'),
  ('FROTA', 'SDC-5F30', 'RCL-1H98', 'RCL-1I38', 'WANDERSON SANTANA DE OLIVEIRA', '023.442.811-26'),
  ('FROTA', 'SDD-5F30', 'PRA-7H19', 'PRA-8I19', 'DANUBIO FERREIRA DE ALECRIM SILVA', '010.713.321-04'),
  ('FROTA', 'SDE-5F30', 'RCL-1I48', 'RCL-1I78', 'ALESSANDRO MARTINS DOS SANTOS', '029.463.051-12'),
  ('FROTA', null, null, null, 'WALFREDO FERREIRA MILHOMEM', '364.214.483-72'),
  ('FROTA', null, null, null, 'WEDERSON FERNANDES VALADAO', '010.090.831-47'),
  ('AGREGADO', 'JJZ-3F90', null, null, 'ADRIANO JOSE DE OLIVEIRA', '992.933.901-91'),
  ('AGREGADO', 'ELQ-7725', null, null, 'FABIO FERNANDES SANTANA', '259.551.758-90'),
  ('AGREGADO', 'NKY-9604', 'NGQ-1593', 'NGQ-1623', 'JANIO RODRIGUES DA SILVA', '037.306.725-29'),
  ('AGREGADO', 'OMJ-1G64', null, null, 'SILVIO REZENDE ALVES JUNIOR', '021.213.761-19'),
  ('AGREGADO', 'TFJ-7C19', null, null, 'JOSE CORTEZ DE LUCENA NETO', '024.589.411-09'),
  ('AGREGADO', 'OML-0727', null, null, 'RODRIGO BELCHIOR VIEIRA BORBA', '879.613.001-63'),
  ('AGREGADO', 'QEW-1J56', 'PRQ-0986', 'PRQ--1176', 'JANIO RODRIGUES DA SILVA', '012.779.611-82'),
  ('AGREGADO', null, null, null, 'DANIEL ROCHA DA SILVA SANTOS', '005.701.871-50')
) as seed(categoria, veiculo, carreta_1, carreta_2, motorista_nome, motorista_cpf)
where not exists (
  select 1
  from public.frota as existing
  where existing.categoria is not distinct from seed.categoria
    and existing.veiculo is not distinct from seed.veiculo
    and existing.carreta_1 is not distinct from seed.carreta_1
    and existing.carreta_2 is not distinct from seed.carreta_2
    and existing.motorista_nome is not distinct from seed.motorista_nome
    and existing.motorista_cpf is not distinct from seed.motorista_cpf
);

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
