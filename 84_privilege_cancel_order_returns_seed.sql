-- =====================================================================
-- Seed 84: privilégio CANCELAR (id 7) na interface `order-returns` —
-- setes-api:NFE.E1.P11.T2 (PM-38; Valdo 2026-12-03, Q-NFE-P1-3 "b" do
-- setes-app: a devolução cancela a NF-e dela). Troca a A-PV12 no último
-- par da devolução: o cancelamento local da devolução faturada passa a
-- existir (mesma barreira da NF-e da venda, D-NE270), e o CANCELAR é da
-- interface do ramo. Com este, a devolução tem os três pares da NF-e.
-- Aplicar ANTES de publicar o setes-api que exige o par (D-PV9: o par
-- consumido entra no catálogo e no seed antes do app). Idempotente;
-- ancorado por i18n_key (nunca id fixo de interface). Tarefa de
-- implantação: vincular o privilégio aos usuários regulares que
-- cancelam a nota da devolução (tb_user_has_privilege).
-- =====================================================================

USE `setes_central`;

INSERT IGNORE INTO `tb_interface_has_privilege`
  (`tb_interface_id`, `tb_privilege_id`, `active`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, p.`id`, 'S', NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN `tb_privilege` p ON p.`id` = 7 AND p.`deleted` = 'N'
 WHERE i.`i18n_key` IN ('order-returns') AND i.`deleted` = 'N';
