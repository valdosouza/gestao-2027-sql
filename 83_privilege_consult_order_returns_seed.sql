-- =====================================================================
-- Seed 83: privilégio CONSULTAR (id 12) na interface `order-returns` —
-- setes-api:NFE.E1.P10.T1 (PM-38; Valdo 2026-12-03, Q-NFE-P1-3 "b" do
-- setes-app: a devolução consulta a NF-e no fisco). Troca a A-PV12 só
-- neste par: o seed 68 deixou `order-returns` × CONSULTAR fora porque a
-- devolução é NF-e e a API da NFS-e não consulta por ela; agora a API
-- fiscal do ramo (a da NF-e) consulta, e o app tem o botão. O CANCELAR da
-- devolução segue fora (setes-api:NFE.E1.P11).
-- Aplicar ANTES de publicar o setes-api que exige o par (D-PV9: o par
-- consumido entra no catálogo e no seed antes do app). Idempotente;
-- ancorado por i18n_key (nunca id fixo de interface). Tarefa de
-- implantação: vincular o privilégio aos usuários regulares que
-- consultam a NF-e da devolução (tb_user_has_privilege).
-- =====================================================================

USE `setes_central`;

INSERT IGNORE INTO `tb_interface_has_privilege`
  (`tb_interface_id`, `tb_privilege_id`, `active`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, p.`id`, 'S', NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN `tb_privilege` p ON p.`id` = 12 AND p.`deleted` = 'N'
 WHERE i.`i18n_key` IN ('order-returns') AND i.`deleted` = 'N';
