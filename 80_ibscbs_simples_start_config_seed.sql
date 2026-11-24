-- =====================================================================
-- Seed 80: data de início da gravação do IBS/CBS do Simples no DAS, na interface `billing`
-- (Framework de Configurações — setes-api:IBS.E9.P5; D-IB141 e A-IB141a, em prompts/prompt_fase_ibs_cbs.md).
--   ibscbs_simples_start — a partir desta data de emissão o faturamento do Simples grava a atividade, o percentual e os valores
--                          do item e RECUSA o mês sem percentual (D-IB140). O padrão é 2027-01-01 (RF-CAL-04). A configuração
--                          só pode ADIAR: o código ignora data anterior a 2027-01-01 (piso), então em 2026 nada muda.
-- Idempotente; ancorado por i18n_key (nunca id fixo). Semear em banco é com o "vai" do Valdo.
-- =====================================================================

USE `setes_central`;

INSERT INTO `tb_interface_has_config`
  (`tb_interface_id`, `name`, `description`, `kind`, `options`, `default_content`, `scope`, `created_at`, `updated_at`, `deleted`)
SELECT i.id, 'ibscbs_simples_start', 'Simples no DAS: a partir desta data de emissão a nota grava o IBS/CBS do Simples e exige o percentual do mês (só adia; nunca antes de 2027-01-01)',
       'Date', NULL, '2027-01-01', 'I', NOW(), NOW(), 'N'
  FROM `tb_interface` i
 WHERE i.i18n_key = 'billing'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_config` c WHERE c.tb_interface_id = i.id AND c.name = 'ibscbs_simples_start');
