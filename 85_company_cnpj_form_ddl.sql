-- =============================================================================
-- 85 — setes_central: a inscrição federal da pessoa jurídica (tb_company.cnpj) só aceita a FORMA CANÔNICA, por CHECK BINÁRIO
--      (ck_company_cnpj_form), e o sentinela '0' sai com o DEFAULT da coluna
-- Escopo: setes
-- Origem: Vault/prompts/prompt_frente_cnpj_alfanumerico.md — D-CJ4 (= Q-CJ4 (c): colação mantida + CHECK BINÁRIO de forma provado no boot
--         pelo NOME; §4.3, parecer do guardião), D-CJ30 (forma canônica nos DOIS grupos — o CHECK é o contrato entre o setes-api e o
--         setes-sync, que já traduz a recusa deste CHECK pelo número E pelo nome em 422 CNPJ_FORM) e D-CJ31 (o sentinela '0' SAI junto com o
--         CHECK: a coluna perde o DEFAULT '0' e o CHECK recusa '0'; empresa sem CNPJ = tb_no_doc). Passo setes-api:CNPJ.E4.P2; ficha
--         Vault/projetos/setes-api/SUBJECT/CNPJ_ALFANUMERICO/ficha-cnpj-e4-p2-check-forma-cnpj.md. PADROES_BANCO §11 regra 11.
--
-- A FORMA: 14 caracteres, 12 letras MAIÚSCULAS ou números + 2 DÍGITOS (o DV, ASCII−48, é conferido pela peça FederalId — o CHECK confere só
-- a forma). A RFB só emite maiúscula e o DV distingue 'a' de 'A': minúscula não é o mesmo CNPJ escrito diferente, é um texto que não é CNPJ.
-- BINÁRIO: a coluna é utf8mb4_general_ci (mantida — D-CJ4) e, nessa colação, o REGEXP aceita minúscula; o COLLATE utf8mb4_bin a recusa.
-- Com só [0-9A-Z] na coluna, a UNIQUE `cnpj` (_ci) fica exata por construção. Num char(14), 14 alfanuméricos + quebra de linha não cabem
-- (o `$` do REGEXP casa antes de uma quebra final — provado no 10.4 em 2026-12-11; aqui não alcança).
--
-- Antes de rodar: a auditoria só-leitura do dia (D-CJ31: "conferir de novo, antes do DDL, que nenhuma linha viva tem '0'"); em
-- 2026-12-11: 402 linhas, todas na forma (401 numéricas + 1 alfanumérica), zero '0'.
--
-- Roda À MÃO em setes_central ANTES do setes-api que confere o CHECK no boot (`assertCompanyCnpjFormCheck` — sem ele o setes-api NÃO sobe),
-- com o usuário dono de sempre (setes-api `scripts/apply-seed.ts 85_company_cnpj_form_ddl.sql`). O ADD CONSTRAINT VALIDA as linhas que
-- existem e reconstrói a tabela: a PRÉ-CONFERÊNCIA para ANTES, pelo nome da causa, com nada mudado — "Table '...SQL85_FALHOU_<causa>'
-- doesn't exist" (molde dos scripts 64/72/75/76/77). Uma linha fora da forma é dado a corrigir pelo Valdo; o script não troca nada.
-- O `apply-seed.ts` manda o arquivo inteiro numa chamada e NÃO mostra os SELECTs: parado pela causa `..._veja_o_relatorio`, o operador lê o
-- relatório rodando à mão o SELECT (2) abaixo (ou a auditoria só-leitura do passo); no Windows a causa vem em minúsculas
-- (lower_case_table_names=1).
-- O DDL é UM ALTER só (tudo ou nada): DROP DEFAULT + DROP CONSTRAINT IF EXISTS + ADD CONSTRAINT — re-executável (o estado final é o mesmo)
-- e troca um CHECK homônimo de outra forma (tentativa anterior) pelo certo (molde da migration 087 do setes-api). `USE` uma vez só: o resto
-- não nomeia o schema (a prova em descartável troca só esta linha — setes-api `scripts/prove-cnpj-e4-p2-checks.ts`). Espelho no sql/01.
-- =============================================================================

SET NAMES utf8mb4;
-- Espera curta = DUAS variáveis (PADROES §11 regra 7): o ALTER pede trava de METADADOS na tb_company, que o setes-api e o setes-sync leem
-- o tempo todo — uma transação ociosa segurando a tabela não pode enfileirar o produto atrás do ALTER. Sem trava em 10 s o script falha.
-- Rode de novo.
SET SESSION lock_wait_timeout = 10;
SET SESSION innodb_lock_wait_timeout = 10;

USE `setes_central`;

-- (1) PRÉ-CONFERÊNCIA da coluna, ANTES de tudo (o relatório e a contagem a comparam em BINÁRIO: noutro conjunto de caracteres parariam por
--     erro genérico, não pela causa): char(14), utf8mb4_general_ci, NOT NULL
SET @sql85_col := (
  SELECT COUNT(*) FROM information_schema.COLUMNS c
   WHERE c.`TABLE_SCHEMA` = DATABASE() AND c.`TABLE_NAME` = 'tb_company' AND c.`COLUMN_NAME` = 'cnpj'
     AND c.`DATA_TYPE` = 'char' AND c.`CHARACTER_MAXIMUM_LENGTH` = 14 AND c.`COLLATION_NAME` = 'utf8mb4_general_ci'
     AND c.`IS_NULLABLE` = 'NO');
SET @sql85_check := IF(@sql85_col = 1, 'DO 0', 'SELECT 1 FROM `SQL85_FALHOU_coluna_cnpj_nao_e_char14_general_ci_not_null`');
PREPARE sql85_check FROM @sql85_check;
EXECUTE sql85_check;
DEALLOCATE PREPARE sql85_check;

-- (2) RELATÓRIO (para o operador ler): as linhas fora da forma, excluídas inclusive, comparadas em BINÁRIO
SELECT `id`, `cnpj`, HEX(`cnpj`) AS `hex`, CHAR_LENGTH(`cnpj`) AS `posicoes`, `deleted`
  FROM `tb_company`
 WHERE NOT (`cnpj` COLLATE utf8mb4_bin REGEXP '^[0-9A-Z]{12}[0-9]{2}$');

-- (3) PRÉ-CONFERÊNCIA das linhas: nenhuma fora da forma (o '0' e o vazio inclusive — D-CJ31), em TODAS as linhas
SET @sql85_out := (
  SELECT COUNT(*) FROM `tb_company` WHERE NOT (`cnpj` COLLATE utf8mb4_bin REGEXP '^[0-9A-Z]{12}[0-9]{2}$'));
SET @sql85_check := IF(@sql85_out = 0, 'DO 0', 'SELECT 1 FROM `SQL85_FALHOU_cnpj_fora_da_forma_em_tb_company_veja_o_relatorio`');
PREPARE sql85_check FROM @sql85_check;
EXECUTE sql85_check;
DEALLOCATE PREPARE sql85_check;

-- (4) O DDL — um ALTER só: o sentinela sai com o DEFAULT (D-CJ31) e o CHECK binário de forma entra (D-CJ4)
ALTER TABLE `tb_company`
  ALTER COLUMN `cnpj` DROP DEFAULT,
  DROP CONSTRAINT IF EXISTS `ck_company_cnpj_form`,
  ADD CONSTRAINT `ck_company_cnpj_form` CHECK (`cnpj` COLLATE utf8mb4_bin REGEXP '^[0-9A-Z]{12}[0-9]{2}$');

-- (5) Para o operador ler: o CHECK e o DEFAULT como ficaram (a conferência que DECIDE é a do boot do setes-api)
SELECT cc.`CONSTRAINT_NAME` AS `check`, cc.`CHECK_CLAUSE` AS `corpo`,
       (SELECT c.`COLUMN_DEFAULT` FROM information_schema.COLUMNS c
         WHERE c.`TABLE_SCHEMA` = DATABASE() AND c.`TABLE_NAME` = 'tb_company' AND c.`COLUMN_NAME` = 'cnpj') AS `default_do_cnpj`
  FROM information_schema.CHECK_CONSTRAINTS cc
 WHERE cc.`CONSTRAINT_SCHEMA` = DATABASE() AND cc.`TABLE_NAME` = 'tb_company';
