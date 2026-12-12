-- =====================================================================
-- Seed 86: interface 'taxes-ibscbs' (Registro da reforma tributária — IBS/CBS)
-- setes-api:IBS.E10.P2 (A-CLS8, A-CLS11, Q-CLS15 (a), Valdo 2026-12-12) —
-- ficha em D:\Vault\projetos\setes-api\SUBJECT\FATURAMENTO\
-- ficha-ibs-e10-p2-registro-da-reforma.md.
-- Cadastro do estabelecimento: descrição, cClassTrib e o diferimento por
-- tributo (tb_taxes_ibscbs + tb_taxes_ibscbs_deferral, migration 090 do
-- setes-api); a regra de tributação aponta para ele. Descrição "Tax Reform"
-- — nunca "Taxas" (a palavra está ocupada, prompt_fase_ibs_cbs.md).
-- Grupo "Registers" (menu Cadastros); kind 'T' (molde do seed 66); sem
-- posição fixa. id DINÂMICO (MAX+1 — lição do seed 40; nunca fixar id de
-- interface).
-- A tela NASCE com os privilégios devidos (D-GE19 + D-PV1): cadastro =
-- VISUALIZAR (6) + INSERIR (1) + ALTERAR (2) + EXCLUIR (3), operados pela
-- guarda por roteador (`gatedModule`), + CONFIGURAR (11 — D-PV25: a tela tem
-- config e campos). Todos ligados pelo id E pelo NOME (um id com outro nome
-- não recebe par — a conferência do fim falha alto).
-- Junto: page_size (lista nova nasce paginada) e o catálogo de campos
-- (description e classification_code — A-CLS11; o diferimento é filha e
-- não entra no catálogo de campos).
-- NENHUM vínculo com cliente e NENHUMA feature flag: a tela aparece no menu
-- do cliente quando o setes-app:IBS.E5.P1 tiver a tela e a tela de
-- Estabelecimentos der o vínculo tb_institution_has_interface (molde do
-- seed 82); a flag técnica morreu para módulo guardado (D-PV36).
-- Idempotente por NOT EXISTS — nunca "INSERT" com IGNORE (D-PR74: o IGNORE
-- rebaixa erro a aviso e a linha some calada; a conferência do fim FALHA ALTO
-- se alguma linha não ficou gravada). Só acrescenta: não altera nem apaga nada.
-- Executar DEPOIS do 64 (privilégios das interfaces), do 68 (cria o
-- privilégio 11 CONFIGURAR) e do script 77 (nomes únicos do catálogo). O seed
-- vai ao banco ANTES de o código subir, com a junção em seguida (Q-CLS15 (a);
-- cabeçalho de setes-api src/shared/auth/privilege-catalog.ts).
-- =====================================================================

USE `setes_central`;

INSERT INTO `tb_interface`
  (`id`, `group_default`, `i18n_key`, `description`, `kind`, `position`, `created_at`, `updated_at`, `deleted`)
SELECT (SELECT COALESCE(MAX(i2.`id`), 0) + 1 FROM `tb_interface` i2),
       'Registers', 'taxes-ibscbs', 'Tax Reform', 'T', NULL, NOW(), NOW(), 'N'
 WHERE NOT EXISTS (SELECT 1 FROM `tb_interface`
                    WHERE `i18n_key` = 'taxes-ibscbs');   -- TODAS as linhas da chave, excluídas inclusive (script 77):
                                                          -- chave excluída NÃO ganha linha nova — a conferência do fim falha alto

-- Os pares da tela: o CRUD da guarda por roteador e o CONFIGURAR (D-PV25), cada um pelo id E pelo nome.
INSERT INTO `tb_interface_has_privilege`
  (`tb_interface_id`, `tb_privilege_id`, `active`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, p.`id`, 'S', NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN (
        SELECT 1 AS id, 'INSERIR' AS name
        UNION ALL SELECT 2,  'ALTERAR'
        UNION ALL SELECT 3,  'EXCLUIR'
        UNION ALL SELECT 6,  'VISUALIZAR'
        UNION ALL SELECT 11, 'CONFIGURAR'
       ) w
  JOIN `tb_privilege` p ON p.`id` = w.`id` AND BINARY p.`description` = w.`name` AND p.`deleted` = 'N'
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'taxes-ibscbs'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_privilege` x
                    WHERE x.`tb_interface_id` = i.`id` AND x.`tb_privilege_id` = p.`id`);

-- Paginação (regra: lista nova nasce paginada — seed 22).
INSERT INTO `tb_interface_has_config`
  (`tb_interface_id`, `name`, `description`, `kind`, `options`, `default_content`, `scope`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, 'page_size',
       'Número de itens exibidos por página na lista de pesquisa.',
       'Options', '10=10;25=25;50=50;100=100', '25', 'U', NOW(), NOW(), 'N'
  FROM `tb_interface` i
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'taxes-ibscbs'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_config` x
                    WHERE x.`tb_interface_id` = i.`id` AND x.`name` = 'page_size');

-- Catálogo de campos configuráveis (A-CLS11, molde do seed 66: field_name = coluna; o motor de campos converte para a chave do
-- corpo — classificationCode). Os dois são obrigatórios no DTO. FORA: id (MAX+1), tb_institution_id (JWT) e o diferimento (filha).
INSERT INTO `tb_interface_has_field`
  (`tb_interface_id`, `field_name`, `table_name`, `kind`, `required`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, f.`field_name`, f.`table_name`, f.`kind`, f.`required`, NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN (
        SELECT 'description' AS field_name, 'tb_taxes_ibscbs' AS table_name, 'String' AS kind, 'S' AS required
        UNION ALL SELECT 'classification_code', 'tb_taxes_ibscbs', 'String', 'S'
       ) f
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'taxes-ibscbs'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_field` x
                    WHERE x.`tb_interface_id` = i.`id` AND x.`field_name` = f.`field_name`);

-- Conferência (FALHA ALTO — molde dos seeds 66 e 82): a interface viva e única com o grupo, o tipo e a descrição daqui; os 5
-- pares (1, 2, 3, 6 e 11), cada um com o NOME do seu id, vivos e ativos; a config page_size e os 2 campos NOMEADOS, vivos. Cada
-- termo é uma FALTA (nunca negativo): linha a mais não cancela falta.
SET @seed86_bad := (
  SELECT (SELECT IF(COUNT(*) = 1, 0, 1) FROM `tb_interface`
           WHERE `i18n_key` = 'taxes-ibscbs' AND `deleted` = 'N'
             AND `group_default` = 'Registers' AND `kind` = 'T' AND `description` = 'Tax Reform')
       + (SELECT IF(COUNT(*) = 1, 0, 1) FROM `tb_interface` WHERE `i18n_key` = 'taxes-ibscbs')
       + (SELECT 5 - COUNT(DISTINCT ip.`tb_privilege_id`)
            FROM `tb_interface` i
            JOIN `tb_interface_has_privilege` ip ON ip.`tb_interface_id` = i.`id` AND ip.`tb_privilege_id` IN (1, 2, 3, 6, 11)
                 AND ip.`deleted` = 'N' AND ip.`active` = 'S'
            JOIN `tb_privilege` p ON p.`id` = ip.`tb_privilege_id` AND p.`deleted` = 'N'
                 AND BINARY p.`description` = ELT(FIELD(p.`id`, 1, 2, 3, 6, 11), 'INSERIR', 'ALTERAR', 'EXCLUIR', 'VISUALIZAR', 'CONFIGURAR')
           WHERE i.`i18n_key` = 'taxes-ibscbs' AND i.`deleted` = 'N')
       + (SELECT 1 - COUNT(DISTINCT c.`name`)
            FROM `tb_interface` i
            JOIN `tb_interface_has_config` c ON c.`tb_interface_id` = i.`id` AND c.`name` = 'page_size' AND c.`deleted` = 'N'
           WHERE i.`i18n_key` = 'taxes-ibscbs' AND i.`deleted` = 'N')
       + (SELECT 2 - COUNT(DISTINCT f.`field_name`)
            FROM `tb_interface` i
            JOIN `tb_interface_has_field` f ON f.`tb_interface_id` = i.`id` AND f.`deleted` = 'N'
                 AND f.`field_name` IN ('description', 'classification_code')
           WHERE i.`i18n_key` = 'taxes-ibscbs' AND i.`deleted` = 'N')
);
SET @seed86_check := IF(@seed86_bad = 0, 'DO 0', 'SELECT 1 FROM `SEED86_FALHOU_interface_par_config_ou_campo_ausente`');
PREPARE seed86_check FROM @seed86_check;
EXECUTE seed86_check;
DEALLOCATE PREPARE seed86_check;
