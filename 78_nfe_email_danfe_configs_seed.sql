-- =====================================================================
-- Seed 78: configurações do E-MAIL e do DANFE da NF-e na interface `billing`
-- (Framework de Configurações — setes-api:NFE.E1.P2.T3; decisões do Valdo de
-- 2026-11-23 em prompts/prompt_onda_nfe_sefaz.md). Quem LÊ é a nfe-api.
--   fiscal_email_auto_send — D-NE261: o e-mail da nota sai sozinho depois da
--                            autorização quando ligado (como o GRL_G_EMAIL_AUTOMATICO
--                            do ERP Desktop, que nasce 'S'); o envio manual continua
--   nfe_email_subject      — D-NE264: assunto do e-mail; {number} = número da nota.
--                            O CORPO é texto padrão fixo (não é configuração)
--   danfe_print_logo       — D-NE262: o DANFE imprime o logo já cadastrado da empresa
--                            (setes_central.tb_institution_theme.logo_path)
-- Idempotente; ancorado por i18n_key (nunca id fixo).
-- =====================================================================

USE `setes_central`;

INSERT INTO `tb_interface_has_config`
  (`tb_interface_id`, `name`, `description`, `kind`, `options`, `default_content`, `scope`, `created_at`, `updated_at`, `deleted`)
SELECT i.id, 'fiscal_email_auto_send', 'Enviar o e-mail da nota ao destinatário automaticamente após a autorização (o envio manual continua disponível)',
       'Boolean', NULL, 'S', 'I', NOW(), NOW(), 'N'
  FROM `tb_interface` i
 WHERE i.i18n_key = 'billing'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_config` c WHERE c.tb_interface_id = i.id AND c.name = 'fiscal_email_auto_send');

INSERT INTO `tb_interface_has_config`
  (`tb_interface_id`, `name`, `description`, `kind`, `options`, `default_content`, `scope`, `created_at`, `updated_at`, `deleted`)
SELECT i.id, 'nfe_email_subject', 'NF-e: assunto do e-mail de envio da nota; {number} é substituído pelo número da nota',
       'String', NULL, 'Envio de NF-e Nº {number}', 'I', NOW(), NOW(), 'N'
  FROM `tb_interface` i
 WHERE i.i18n_key = 'billing'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_config` c WHERE c.tb_interface_id = i.id AND c.name = 'nfe_email_subject');

INSERT INTO `tb_interface_has_config`
  (`tb_interface_id`, `name`, `description`, `kind`, `options`, `default_content`, `scope`, `created_at`, `updated_at`, `deleted`)
SELECT i.id, 'danfe_print_logo', 'DANFE: imprimir o logo cadastrado da empresa',
       'Boolean', NULL, 'S', 'I', NOW(), NOW(), 'N'
  FROM `tb_interface` i
 WHERE i.i18n_key = 'billing'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_config` c WHERE c.tb_interface_id = i.id AND c.name = 'danfe_print_logo');
