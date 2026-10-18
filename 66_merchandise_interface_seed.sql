-- =====================================================================
-- Seed 66: interface 'merchandise' (Produtos — cadastro de MERCADORIA, onda 1)
-- Infra-IA/prompts/prompt_modulo_products.md §16 (D-PR1…D-PR31, 2026-10-17/18).
-- Grupo "Registers" (menu Cadastros); kind 'T' = VENDÁVEL — tela irmã de
-- "Serviços" (D6 do serviço); módulo/URL = o nome da tabela (D-PR3).
-- LIBERAÇÃO COMERCIAL (D3 do serviço / D-PR14): só para institution SEM
-- tb_sync_api_key ativa — item 7 do §10.3 do prompt_cancelamento_nota.md.
-- id DINÂMICO (MAX+1 — lição do seed 40; nunca fixar id de interface).
-- Junto: page_size (lista nova nasce paginada), flag retroativa e o catálogo
-- de campos configuráveis. NENHUM contrato (D-PR14 — ver abaixo).
-- Idempotente (NOT EXISTS / INSERT IGNORE). Executar após o 64 (privilégios
-- das interfaces) e o 65 (tela institution-interfaces, D-PV11) — os dois são
-- de OUTRAS sessões; este nasceu 64 numa worktree e foi renumerado 65 → 66 ao
-- conferir o repo `sql` em 2026-10-18 (conferir DE NOVO antes da janela) e após a migration
-- 071 do setes-api (tb_merchandise_trade_unit).
-- A tela NASCE com os privilégios devidos (D-GE19 + D-PV1 do
-- prompt_privilegios_interfaces.md): cadastro = VISUALIZAR (6) + INSERIR (1)
-- + ALTERAR (2) + EXCLUIR (3) — molde de `services` no seed 64 — + o ato
-- CATALOGAR (10, novo — D-PR33).
-- =====================================================================

USE `setes_central`;

INSERT INTO `tb_interface`
  (`id`, `group_default`, `i18n_key`, `description`, `kind`, `position`, `created_at`, `updated_at`, `deleted`)
SELECT (SELECT COALESCE(MAX(i2.`id`), 0) + 1 FROM `tb_interface` i2),
       'Registers', 'merchandise', 'Products', 'T', NULL, NOW(), NOW(), 'N'
 WHERE NOT EXISTS (SELECT 1 FROM `tb_interface`
                    WHERE `i18n_key` = 'merchandise' AND `deleted` = 'N');

-- SEM contrato por seed (D-PR14 — gate socrático da onda 1, 2026-10-18): a Setes tem
-- tb_sync_api_key ATIVA (o legado grava tb_product/tb_merchandise dela) e a D-PR14 só libera
-- `merchandise` para institution SEM sincronizador. O contrato é concedido pela tela de
-- Institutions no roteiro de implantação web (item 7 do §10.3 do prompt_cancelamento_nota.md).

-- Ato próprio CATALOGAR (D-PR33, Valdo 2026-10-18): criar marca/unidade/embalagem
-- no catálogo CENTRAL — compartilhado entre clientes, o 1º criador fixa a
-- descrição para todos. Exigido em POST /api/merchandise/{brands,measures,
-- packages} (`requirePrivilege`); admin passa (D32). Id 10 = o próximo livre
-- do catálogo (conferido em 2026-10-18: 1…9).
INSERT IGNORE INTO `tb_privilege` (`id`, `description`, `created_at`, `updated_at`, `deleted`)
VALUES (10, 'CATALOGAR', NOW(), NOW(), 'N');

-- Privilégios devidos da tela (D-GE19 / D-PV1): o catálogo os recebe JÁ; o código
-- passa a conferir o CRUD na onda da D-PV2 (guarda por roteador). + CATALOGAR.
INSERT IGNORE INTO `tb_interface_has_privilege`
  (`tb_interface_id`, `tb_privilege_id`, `active`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, p.`id`, 'S', NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN `tb_privilege` p ON p.`id` IN (1, 2, 3, 6, 10) AND p.`deleted` = 'N'
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'merchandise';

-- Paginação (regra: lista nova nasce paginada — seed 22).
INSERT IGNORE INTO `tb_interface_has_config`
  (`tb_interface_id`, `name`, `description`, `kind`, `options`, `default_content`, `scope`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, 'page_size',
       'Número de itens exibidos por página na lista de pesquisa.',
       'Options', '10=10;25=25;50=50;100=100', '25', 'U', NOW(), NOW(), 'N'
  FROM `tb_interface` i
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'merchandise';

-- Gate técnico /api/merchandise para institutions EXISTENTES (novas ganham
-- via insertDefaultFlags).
INSERT IGNORE INTO `tb_feature_flag`
  (`id`, `tb_institution_id`, `module_key`, `enabled`, `created_at`, `updated_at`, `deleted`)
SELECT (SELECT COALESCE(MAX(f2.id), 0) FROM `tb_feature_flag` f2) + i.rn,
       i.id, 'merchandise', TRUE, NOW(), NOW(), 'N'
FROM (
  SELECT t.id, ROW_NUMBER() OVER (ORDER BY t.id) AS rn
  FROM `tb_institution` t
  WHERE t.deleted = 'N'
    AND NOT EXISTS (SELECT 1 FROM `tb_feature_flag` f
                    WHERE f.tb_institution_id = t.id
                      AND f.module_key = 'merchandise')
) i;

-- Catálogo de campos configuráveis (Fase 2 campos). Baseline técnico 'S' só
-- no que o DTO exige: description, tb_category_id, tb_brand_id (D-PR5),
-- tb_measure_id (unidade-base — D-PR1). NCM fica 'N' (o faturamento barra
-- sem ele — MISSING_NCM; o cliente pode apertar). FORA: id (MAX+1),
-- tb_institution_id (JWT), kind (P/M — domínio fechado do DTO), designações
-- e níveis adicionais (sub-rota própria). Chave do payload em setes-api
-- src/modules/merchandise/merchandise.dto.ts (MERCHANDISE_FIELD_PATHS).
INSERT IGNORE INTO `tb_interface_has_field`
  (`tb_interface_id`, `field_name`, `table_name`, `kind`, `required`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, f.`field_name`, f.`table_name`, f.`kind`, f.`required`, NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN (
        SELECT 'identifier' AS field_name, 'tb_product' AS table_name, 'String' AS kind, 'N' AS required
        UNION ALL SELECT 'description',           'tb_product',                'String',  'S'
        UNION ALL SELECT 'tb_category_id',        'tb_product',                'Integer', 'S'
        UNION ALL SELECT 'tb_financial_plans_id', 'tb_product',                'Integer', 'N'
        UNION ALL SELECT 'active',                'tb_product',                'Boolean', 'N'
        UNION ALL SELECT 'note',                  'tb_product',                'String',  'N'
        UNION ALL SELECT 'tb_brand_id',           'tb_merchandise',            'Integer', 'S'
        UNION ALL SELECT 'ncm',                   'tb_merchandise',            'String',  'N'
        UNION ALL SELECT 'cest',                  'tb_merchandise',            'String',  'N'
        UNION ALL SELECT 'source',                'tb_merchandise',            'String',  'N'
        UNION ALL SELECT 'kind_tributary',        'tb_merchandise',            'String',  'N'
        UNION ALL SELECT 'tb_measure_id',         'tb_merchandise_trade_unit', 'Integer', 'S'
        UNION ALL SELECT 'tb_package_id',         'tb_merchandise_trade_unit', 'Integer', 'N'
        UNION ALL SELECT 'gtin',                  'tb_merchandise_trade_unit', 'String',  'N'
       ) f
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'merchandise';

-- Conferência (FALHA ALTO — molde do seed 64; gate socrático do delta da Rodada 4):
-- o id 10 tem de ser o CATALOGAR (a tela Privilégios do Super cunha por MAX+1 — um 10
-- nascido por lá antes deste seed faria o INSERT IGNORE ligar os pares ao privilégio
-- errado e o app, que compara pelo NOME, esconderia o botão) e os 5 pares da tela têm
-- de existir (interface renomeada / INSERT ignorado em silêncio = falha).
SET @seed66_bad := (
  SELECT (SELECT COUNT(*) FROM `tb_privilege` WHERE `id` = 10 AND (`description` <> 'CATALOGAR' OR `deleted` <> 'N'))
       + (SELECT 5 - COUNT(*)
            FROM `tb_interface` i
            JOIN `tb_interface_has_privilege` ip ON ip.`tb_interface_id` = i.`id` AND ip.`tb_privilege_id` IN (1, 2, 3, 6, 10)
           WHERE i.`i18n_key` = 'merchandise' AND i.`deleted` = 'N')
);
SET @seed66_check := IF(@seed66_bad = 0, 'DO 0', 'SELECT 1 FROM `SEED66_FALHOU_privilegio_10_ou_par_ausente`');
PREPARE seed66_check FROM @seed66_check;
EXECUTE seed66_check;
DEALLOCATE PREPARE seed66_check;
