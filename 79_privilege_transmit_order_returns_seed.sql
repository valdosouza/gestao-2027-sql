-- =====================================================================
-- Seed 79: privilégio TRANSMITIR (id 9) na interface `order-returns` —
-- setes-api:NFE.E1.P4.T2 (prompt_onda_nfe_sefaz.md D-E14 e D-NE25: o 1º
-- release da NF-e transmite venda E devolução; "exige TRANSMITIR em
-- order-returns"). O seed 59 só ligou `service-orders` e `orders`.
-- Aplicar ANTES de publicar o setes-api que exige o par (D-PV9: o par
-- consumido entra no catálogo e no seed antes do app). Idempotente;
-- ancorado por i18n_key (nunca id fixo de interface). Tarefa de
-- implantação: vincular o privilégio aos usuários regulares que
-- transmitem a devolução (tb_user_has_privilege).
-- =====================================================================

USE `setes_central`;

INSERT IGNORE INTO `tb_interface_has_privilege`
  (`tb_interface_id`, `tb_privilege_id`, `active`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, p.`id`, 'S', NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN `tb_privilege` p ON p.`id` = 9 AND p.`deleted` = 'N'
 WHERE i.`i18n_key` IN ('order-returns') AND i.`deleted` = 'N';
