-- =====================================================================
-- Seed 88: tratamento da diferença para MAIS entre o total que o fisco devolveu na NFS-e e o que o ERP faturou, na interface
-- `billing` (Framework de Configurações — setes-api:IBS.E9.P2; D-IB148 e D-IB149, em prompts/prompt_fase_ibs_cbs.md §15.7).
--   service_total_divergence — A = só avisar (padrão: a pendência aparece e o usuário registra a ciência) · B = permitir gerar o
--                              título complementar da diferença, sempre por ato do usuário (a parcela nova do mesmo pedido,
--                              D-IB150). Por empresa (escopo I): o estabelecimento entra pelo regime datado. A diferença para
--                              menos não tem opção (sempre pendência) e a explicada pelo DAS não gera pendência (D-IB154).
-- Idempotente; ancorado por i18n_key (nunca id fixo). Semear em banco é com o "vai" do Valdo.
-- =====================================================================

USE `setes_central`;

INSERT INTO `tb_interface_has_config`
  (`tb_interface_id`, `name`, `description`, `kind`, `options`, `default_content`, `scope`, `created_at`, `updated_at`, `deleted`)
SELECT i.id, 'service_total_divergence', 'NFS-e: quando o total que o fisco devolveu é maior que o faturado, só avisar ou permitir gerar o título complementar da diferença (sempre por ato do usuário)',
       'Options', 'A=Só avisar;B=Permitir título complementar', 'A', 'I', NOW(), NOW(), 'N'
  FROM `tb_interface` i
 WHERE i.i18n_key = 'billing'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_config` c WHERE c.tb_interface_id = i.id AND c.name = 'service_total_divergence');
