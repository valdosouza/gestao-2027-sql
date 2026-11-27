-- =====================================================================
-- 81 — IBS/CBS do regime regular (passo setes-api:IBS.E9.P4; D-IB135, D-IB143, D-IB144, D-IB145 — Vault,
-- prompts/prompt_fase_ibs_cbs.md): a REDUÇÃO de alíquota de cada classificação e a tabela de ALÍQUOTAS datada.
--
-- (1) `ibs_reduction_rate` e `cbs_reduction_rate` na história do cClassTrib (`tb_tax_ibscbs_classification_validity`): são
--     `pRedIBS` e `pRedCBS` da IT (RF-CLS-09), gravados pela carga do catálogo (rotina do Super). NULL = carga anterior a este
--     script: o faturamento do regime regular RECUSA até a recarga (falha fechada, como o D-IB113); 0 = sem redução.
-- (2) `tb_tax_ibscbs_rate`: a alíquota NOMINAL de cada tributo por vigência (U = IBS da UF, M = IBS do município, C = CBS), da lei,
--     nacional (a jurisdição, se a alíquota variar por UF ou município, nasce como exceção ao lado). PK (`tax`, `valid_from`): duas
--     linhas do mesmo tributo com o mesmo início não existem. O seed traz só o que a norma FIXA (NT 2025.002 v1.53, rej. 1026,
--     1036 e 1037; LC 214, arts. 343, 344 e 346): 2025-2026 e o IBS de 2027-2028. A CBS de 2027 em diante NÃO tem linha (RF-CAL-02:
--     "aguardar legislação"): entra à mão, por script, quando o Senado fixar; sem linha o faturamento do regular recusa.
-- ORDEM DE DEPLOY: este script ANTES do setes-api que o lê (as consultas da peça referenciam as colunas e a tabela) e ANTES da
-- carga do catálogo com o modelo 55. Re-executável (ADD COLUMN IF NOT EXISTS, CREATE TABLE IF NOT EXISTS, INSERT ... ON DUPLICATE KEY UPDATE sem efeito: linha igual não muda e dado inválido dá ERRO).
-- Executar após o 63. Escrita em banco é do Valdo.
-- =====================================================================
USE `setes_central`;

ALTER TABLE `tb_tax_ibscbs_classification_validity`
  ADD COLUMN IF NOT EXISTS `ibs_reduction_rate` DECIMAL(7,4) DEFAULT NULL
    COMMENT 'pRedIBS da IT (0 a 100): redução da alíquota do IBS (UF e município), NULL = ainda não carregado (script 81)'
    AFTER `requires_regular_taxation`,
  ADD COLUMN IF NOT EXISTS `cbs_reduction_rate` DECIMAL(7,4) DEFAULT NULL
    COMMENT 'pRedCBS da IT (0 a 100): redução da alíquota da CBS, NULL = ainda não carregado (script 81)'
    AFTER `ibs_reduction_rate`;

ALTER TABLE `tb_tax_ibscbs_classification_validity`
  ADD CONSTRAINT IF NOT EXISTS `ck_ibscbs_validity_reduction`
    CHECK ((`ibs_reduction_rate` IS NULL OR `ibs_reduction_rate` BETWEEN 0 AND 100)
       AND (`cbs_reduction_rate` IS NULL OR `cbs_reduction_rate` BETWEEN 0 AND 100));

CREATE TABLE IF NOT EXISTS `tb_tax_ibscbs_rate` (
  `tax`         CHAR(1) NOT NULL COMMENT 'U = IBS da UF · M = IBS do municipio · C = CBS',
  `valid_from`  DATE NOT NULL,
  `valid_until` DATE DEFAULT NULL COMMENT 'NULL = em aberto',
  `rate`        DECIMAL(7,4) NOT NULL COMMENT 'Aliquota nominal em percentual (0 a 100, ate 4 casas)',
  `legal_basis` VARCHAR(255) DEFAULT NULL,
  `tb_user_id`  INT DEFAULT NULL COMMENT 'Quem cadastrou a mao (NULL = semeado pela norma)',
  `created_at`  DATETIME DEFAULT NULL,
  `updated_at`  DATETIME DEFAULT NULL,
  `deleted`     CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tax`, `valid_from`),
  CONSTRAINT `ck_ibscbs_rate_tax` CHECK (`tax` COLLATE utf8mb4_bin IN ('U', 'M', 'C')),
  CONSTRAINT `ck_ibscbs_rate_range` CHECK (`rate` BETWEEN 0 AND 100),
  CONSTRAINT `ck_ibscbs_rate_period` CHECK (`valid_until` IS NULL OR `valid_until` >= `valid_from`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO `tb_tax_ibscbs_rate`
  (`tax`, `valid_from`, `valid_until`, `rate`, `legal_basis`, `created_at`, `updated_at`, `deleted`) VALUES
  ('U', '2025-01-01', '2026-12-31', 0.1000, 'NT 2025.002 v1.53 (rej. 1026); LC 214, art. 343', NOW(), NOW(), 'N'),
  ('M', '2025-01-01', '2026-12-31', 0.0000, 'NT 2025.002 v1.53 (rej. 1026); LC 214, art. 343', NOW(), NOW(), 'N'),
  ('C', '2025-01-01', '2026-12-31', 0.9000, 'NT 2025.002 v1.53 (rej. 1026); LC 214, art. 346', NOW(), NOW(), 'N'),
  ('U', '2027-01-01', '2028-12-31', 0.0500, 'NT 2025.002 v1.53 (rej. 1036); LC 214, art. 344', NOW(), NOW(), 'N'),
  ('M', '2027-01-01', '2028-12-31', 0.0500, 'NT 2025.002 v1.53 (rej. 1036); LC 214, art. 344', NOW(), NOW(), 'N')
ON DUPLICATE KEY UPDATE `tax` = `tax`;
