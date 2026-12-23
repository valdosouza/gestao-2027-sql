-- =============================================================================
-- 89 — setes_central: a marca "tela só da Setes" vira coluna própria da tela (tb_interface.vendor_only), e deixa de sair do NOME do
--      grupo padrão ('Super')
-- Escopo: setes
-- Origem: SETES-APP#40 (Vault/projetos/setes-app/_REGISTRY/DECISIONS.md) e PM-42 — passo setes-api:MENU.E3.P6. Desenho com o parecer do
--         guardião conceitual e as cinco respostas do Valdo de 2026-12-23: Vault/projetos/setes-api/SUBJECT/MENU/
--         parecer-menu-e3-p6-marca-tela-da-setes.md (§9); ficha Vault/projetos/setes-api/SUBJECT/MENU/ficha-menu-e3-p6-marca-tela-da-setes.md.
--         PADROES_BANCO §2 (flag char(1) S/N; flag de catálogo NOT NULL SEM default) e §11 regra 11 (CHECK BINÁRIO, provado no boot pelo NOME).
--
-- A MARCA diz DE QUEM é a tela: 'S' = da Setes (não vai ao menu do cliente, não se vende, não entra no cadastro de módulos); 'N' = tela do
-- cliente. O `group_default` fica só como RÓTULO do arranjo (o Super pode renomear "Super" sem mudar quem vê a tela). As delegáveis da
-- D-PV11 (hoje `institution-interfaces`) são telas da Setes: nascem com 'S'; a lista delas segue no código (setes-api
-- src/shared/auth/delegable-interfaces.ts) e na view 70.
--
-- SEM DEFAULT no estado final (decisão 2): quem grava a tela grava a marca. O registro de telas da auth-api precisa gravar `vendor_only`
-- (passo próprio da auth-api, na mesma janela — decisão 3): com este script aplicado e a auth-api antiga, o cadastro de tela NOVA é
-- recusado (a alteração de tela não toca a coluna e segue). Seed novo de tela, depois deste script, grava `vendor_only` na lista de
-- colunas (decisão 5). Só ESTE script cria a coluna: o 01 traz um comentário, sem a coluna — os seeds antigos (06, 13, 25, 26, 27, 32, 40,
-- 41, 42, 43, 44, 46, 48, 49, 50, 65, 66, 82 e 86) gravam a tb_interface com lista de colunas sem ela e rodam ANTES deste.
--
-- O ATO e a VOLTA (idempotência pelo ESTADO da coluna, não pelo critério):
--   (3) a coluna nasce com DEFAULT 'N' PROVISÓRIO;
--   (4) enquanto o DEFAULT existir, as telas do grupo 'Super' (todas as linhas, excluídas inclusive — a volta da excluída revive a MESMA
--       linha, 01 §tb_interface; suposição apoiada na A-PV28, ainda a ratificar) recebem 'S';
--   (5) conferência: nenhuma do grupo ficou com 'N' — ANTES de fechar, para a falha deixar o ato aberto (a volta do script o completa);
--   (6) UM ALTER só fecha o ato: tira o DEFAULT e põe o CHECK binário.
--   Sem o DEFAULT, o ato terminou: a volta do script NÃO roda o (4) — uma desmarcação deliberada do Super depois do ato fica como está.
--   Com o DEFAULT ainda lá, o boot do setes-api recusa subir (`assertInterfaceVendorOnly`, src/shared/catalog/vendor-only.ts).
--
-- A GRAFIA: o critério é a regra do menu de hoje (`group_default = 'Super'` na colação da coluna — _ci, PAD SPACE). Uma linha que bate aí
-- mas não é exatamente 'Super' (caixa ou espaço) hoje some do menu e a auth-api a vende: o script PARA antes de mudar qualquer coisa e a
-- linha volta ao Valdo. A grafia exata é conferida pelo HEX: em MariaDB 10.4 o `COLLATE utf8mb4_bin` também é PAD SPACE ('Super ' =
-- 'Super').
--
-- Roda À MÃO em setes_central ANTES do setes-api que confere a marca no boot, pela conta de MIGRAÇÃO (setes-api
-- `SQL_DIR=<pasta do sql> npx tsx scripts/apply-seed.ts 89_interface_vendor_only_ddl.sql`). O UPDATE dispara o gatilho de lista positiva
-- `tg_auth_a2_tb_interface_bu` (auth-api ops/access-freeze-central.sql): a conta tem de estar na lista aplicada (no dev, 2026-12-23:
-- 'auth_api', 'setes_migration'). A PRÉ-CONFERÊNCIA para ANTES, pelo nome da causa, com nada mudado — "Table '...SQL89_FALHOU_<causa>'
-- doesn't exist" (molde dos scripts 64/72/75/76/77/85). O `apply-seed.ts` manda o arquivo inteiro numa chamada e NÃO mostra os SELECTs:
-- parado pela causa `..._veja_o_relatorio`, o operador roda à parte, só lendo, o SELECT (2). No Windows a causa vem em minúsculas
-- (lower_case_table_names=1). `USE` uma vez só e todo `information_schema` por DATABASE(): a prova em descartável troca só esta linha
-- (setes-api `scripts/prove-menu-e3-p6-vendor-only.ts`).
-- =============================================================================

SET NAMES utf8mb4;
-- Espera curta = DUAS variáveis (PADROES §11 regra 7): o ALTER pede trava de METADADOS na tb_interface, que o setes-api e a auth-api leem
-- o tempo todo — uma transação ociosa segurando a tabela não pode enfileirar o produto atrás do ALTER. Sem trava em 10 s o script falha.
-- Rode de novo.
SET SESSION lock_wait_timeout = 10;
SET SESSION innodb_lock_wait_timeout = 10;

USE `setes_central`;

-- (1) PRÉ-CONFERÊNCIA da tabela: a tb_interface existe com as colunas que o critério e o AFTER usam
SET @sql89_cols := (
  SELECT COUNT(*) FROM information_schema.COLUMNS c
   WHERE c.`TABLE_SCHEMA` = DATABASE() AND c.`TABLE_NAME` = 'tb_interface' AND c.`COLUMN_NAME` IN ('group_default', 'kind'));
SET @sql89_check := IF(@sql89_cols = 2, 'DO 0', 'SELECT 1 FROM `SQL89_FALHOU_tb_interface_sem_group_default_ou_kind`');
PREPARE sql89_check FROM @sql89_check;
EXECUTE sql89_check;
DEALLOCATE PREPARE sql89_check;

-- (2) RELATÓRIO (para o operador ler): as linhas que a regra do menu trata como 'Super' sem a grafia exata (excluídas inclusive)
SELECT `id`, `i18n_key`, `group_default`, HEX(`group_default`) AS `hex`, `deleted`
  FROM `tb_interface`
 WHERE `group_default` = 'Super' AND HEX(`group_default`) <> HEX('Super');

-- (2b) PRÉ-CONFERÊNCIA da grafia: nenhuma
SET @sql89_out := (
  SELECT COUNT(*) FROM `tb_interface` WHERE `group_default` = 'Super' AND HEX(`group_default`) <> HEX('Super'));
SET @sql89_check := IF(@sql89_out = 0, 'DO 0', 'SELECT 1 FROM `SQL89_FALHOU_grafia_do_super_veja_o_relatorio`');
PREPARE sql89_check FROM @sql89_check;
EXECUTE sql89_check;
DEALLOCATE PREPARE sql89_check;

-- (3) A COLUNA, se ainda não existe — com o DEFAULT 'N' PROVISÓRIO (o ato aberto)
SET @sql89_has := (
  SELECT COUNT(*) FROM information_schema.COLUMNS c
   WHERE c.`TABLE_SCHEMA` = DATABASE() AND c.`TABLE_NAME` = 'tb_interface' AND c.`COLUMN_NAME` = 'vendor_only');
SET @sql89_ddl := IF(@sql89_has = 0,
  'ALTER TABLE `tb_interface` ADD COLUMN `vendor_only` char(1) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT ''N'' AFTER `kind`',
  'DO 0');
PREPARE sql89_ddl FROM @sql89_ddl;
EXECUTE sql89_ddl;
DEALLOCATE PREPARE sql89_ddl;

-- (4) O PREENCHIMENTO — só com o ato aberto (a coluna ainda com DEFAULT); `updated_at` fica como está (mudou a forma da tabela, não a tela)
SET @sql89_open := (
  SELECT COUNT(*) FROM information_schema.COLUMNS c
   WHERE c.`TABLE_SCHEMA` = DATABASE() AND c.`TABLE_NAME` = 'tb_interface' AND c.`COLUMN_NAME` = 'vendor_only'
     AND c.`COLUMN_DEFAULT` IS NOT NULL);
SET @sql89_fill := IF(@sql89_open = 1,
  'UPDATE `tb_interface` SET `vendor_only` = ''S'' WHERE `group_default` = ''Super'' AND `vendor_only` <> ''S''',
  'DO 0');
PREPARE sql89_fill FROM @sql89_fill;
EXECUTE sql89_fill;
DEALLOCATE PREPARE sql89_fill;

-- (5) CONFERÊNCIA do preenchimento, ANTES de fechar o ato e só quando o (4) rodou nesta execução: nenhuma do grupo ficou com 'N'
SET @sql89_left := IF(@sql89_open = 1,
  (SELECT COUNT(*) FROM `tb_interface` WHERE `group_default` = 'Super' AND `vendor_only` <> 'S'),
  0);
SET @sql89_check := IF(@sql89_left = 0, 'DO 0', 'SELECT 1 FROM `SQL89_FALHOU_super_sem_marca`');
PREPARE sql89_check FROM @sql89_check;
EXECUTE sql89_check;
DEALLOCATE PREPARE sql89_check;

-- (6) O ATO SE FECHA — um ALTER só (tudo ou nada): o DEFAULT provisório sai e o CHECK binário entra. Re-executável (o estado final é o
--     mesmo) e troca um CHECK homônimo de outra forma pelo certo (molde do 85)
ALTER TABLE `tb_interface`
  ALTER COLUMN `vendor_only` DROP DEFAULT,
  DROP CONSTRAINT IF EXISTS `ck_interface_vendor_only`,
  ADD CONSTRAINT `ck_interface_vendor_only` CHECK (`vendor_only` COLLATE utf8mb4_bin IN ('S','N'));

-- (7) Para o operador ler: a coluna, o CHECK e as contagens por marca (a conferência que DECIDE é a do boot do setes-api)
SELECT c.`COLUMN_TYPE` AS `tipo`, c.`COLLATION_NAME` AS `colacao`, c.`IS_NULLABLE` AS `nulo`, c.`COLUMN_DEFAULT` AS `default_da_marca`
  FROM information_schema.COLUMNS c
 WHERE c.`TABLE_SCHEMA` = DATABASE() AND c.`TABLE_NAME` = 'tb_interface' AND c.`COLUMN_NAME` = 'vendor_only';
SELECT cc.`CONSTRAINT_NAME` AS `check`, cc.`CHECK_CLAUSE` AS `corpo`
  FROM information_schema.CHECK_CONSTRAINTS cc
 WHERE cc.`CONSTRAINT_SCHEMA` = DATABASE() AND cc.`TABLE_NAME` = 'tb_interface' AND cc.`CONSTRAINT_NAME` = 'ck_interface_vendor_only';
SELECT `vendor_only`, `deleted`, COUNT(*) AS `telas` FROM `tb_interface` GROUP BY `vendor_only`, `deleted`;
