-- =====================================================================
-- Seed 66: interface 'merchandise' (Produtos — cadastro de MERCADORIA, onda 1)
-- Infra-IA/prompts/prompt_modulo_products.md §16 (D-PR1…D-PR31, 2026-10-17/18).
-- Grupo "Registers" (menu Cadastros); kind 'T' = VENDÁVEL — tela irmã de
-- "Serviços" (D6 do serviço); módulo/URL = o nome da tabela (D-PR3).
-- LIBERAÇÃO COMERCIAL (D3 do serviço / D-PR14): só para institution SEM
-- tb_sync_api_key ativa — item 7 do §10.3 do prompt_cancelamento_nota.md.
-- id DINÂMICO (MAX+1 — lição do seed 40; nunca fixar id de interface).
-- Junto: page_size (lista nova nasce paginada) e o catálogo de campos
-- configuráveis. NENHUM contrato (D-PR14 — ver abaixo) e NENHUMA feature flag:
-- o módulo passa pela guarda por roteador (`gatedModule`) e a flag técnica
-- morreu para módulo guardado (D-PV36 — a licença é o vínculo
-- tb_institution_has_interface; flag sem consumidor é defeito).
-- Idempotente por NOT EXISTS — NUNCA INSERT IGNORE (D-PR74, Valdo 2026-11-22: o
-- IGNORE rebaixa erro a aviso e a linha some calada; a conferência do fim FALHA
-- ALTO se alguma linha não ficou gravada). Executar DEPOIS do 64 (privilégios
-- das interfaces), do 65 (tela institution-interfaces, D-PV11), do 68 (cria o
-- privilégio 11 CONFIGURAR) e do script 77 (nomes únicos do catálogo), e depois
-- da migration 071 do setes-api (tb_merchandise_trade_unit). Nasceu 64 numa
-- worktree e foi renumerado 65 → 66 em 2026-10-18.
-- A tela NASCE com os privilégios devidos (D-GE19 + D-PV1 do
-- prompt_privilegios_interfaces.md): cadastro = VISUALIZAR (6) + INSERIR (1)
-- + ALTERAR (2) + EXCLUIR (3) — molde de `services` no seed 64 — + o ato
-- CATALOGAR (10, novo — D-PR33) + CONFIGURAR (11 — D-PV25).
-- =====================================================================

USE `setes_central`;

INSERT INTO `tb_interface`
  (`id`, `group_default`, `i18n_key`, `description`, `kind`, `position`, `created_at`, `updated_at`, `deleted`)
SELECT (SELECT COALESCE(MAX(i2.`id`), 0) + 1 FROM `tb_interface` i2),
       'Registers', 'merchandise', 'Products', 'T', NULL, NOW(), NOW(), 'N'
 WHERE NOT EXISTS (SELECT 1 FROM `tb_interface`
                    WHERE `i18n_key` = 'merchandise');   -- TODAS as linhas da chave, excluídas inclusive (script 77, A-PV28):
                                                         -- chave excluída NÃO ganha linha nova — a conferência do fim falha alto

-- SEM contrato por seed (D-PR14 — gate socrático da onda 1, 2026-10-18): a Setes tem
-- tb_sync_api_key ATIVA (o legado grava tb_product/tb_merchandise dela) e a D-PR14 só libera
-- `merchandise` para institution SEM sincronizador. O contrato é concedido pela tela de
-- Institutions no roteiro de implantação web (item 7 do §10.3 do prompt_cancelamento_nota.md).

-- Ato próprio CATALOGAR (D-PR33, Valdo 2026-10-18): criar marca/unidade/embalagem
-- no catálogo CENTRAL — compartilhado entre clientes, o 1º criador fixa a
-- descrição para todos. Exigido em POST /api/merchandise/{brands,measures,
-- packages} (`privilegeAct` sob a guarda do roteador); admin passa (D32). Id 10 = o próximo livre
-- do catálogo (conferido em 2026-10-18: 1…9).
INSERT INTO `tb_privilege` (`id`, `description`, `created_at`, `updated_at`, `deleted`)
SELECT 10, 'CATALOGAR', NOW(), NOW(), 'N'
 WHERE NOT EXISTS (SELECT 1 FROM `tb_privilege` WHERE `id` = 10);

-- Privilégios devidos da tela (D-GE19 / D-PV1): o catálogo os recebe JÁ; o código
-- confere o CRUD pela guarda por roteador (D-PV2). + CATALOGAR, ligado pelo NOME
-- (um 10 com outro nome não recebe par — a conferência do fim falha alto).
INSERT INTO `tb_interface_has_privilege`
  (`tb_interface_id`, `tb_privilege_id`, `active`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, p.`id`, 'S', NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN `tb_privilege` p ON p.`id` IN (1, 2, 3, 6, 10) AND p.`deleted` = 'N'
       AND (p.`id` <> 10 OR BINARY p.`description` = 'CATALOGAR')
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'merchandise'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_privilege` x
                    WHERE x.`tb_interface_id` = i.`id` AND x.`tb_privilege_id` = p.`id`);

-- Paginação (regra: lista nova nasce paginada — seed 22).
INSERT INTO `tb_interface_has_config`
  (`tb_interface_id`, `name`, `description`, `kind`, `options`, `default_content`, `scope`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, 'page_size',
       'Número de itens exibidos por página na lista de pesquisa.',
       'Options', '10=10;25=25;50=50;100=100', '25', 'U', NOW(), NOW(), 'N'
  FROM `tb_interface` i
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'merchandise'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_config` x
                    WHERE x.`tb_interface_id` = i.`id` AND x.`name` = 'page_size');

-- CONFIGURAR (11 — D-PV25, seed 68): toda interface com config ou campo no catálogo tem o par; esta tela cria os dois
-- (molde do seed 65). O 68 roda ANTES deste na janela e só cobre as interfaces que já existiam.
INSERT INTO `tb_interface_has_privilege`
  (`tb_interface_id`, `tb_privilege_id`, `active`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, p.`id`, 'S', NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN `tb_privilege` p ON p.`id` = 11 AND BINARY p.`description` = 'CONFIGURAR' AND p.`deleted` = 'N'
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'merchandise'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_privilege` x
                    WHERE x.`tb_interface_id` = i.`id` AND x.`tb_privilege_id` = p.`id`);

-- Catálogo de campos configuráveis (Fase 2 campos). Baseline técnico 'S' só
-- no que o DTO exige: description, tb_category_id, tb_brand_id (D-PR5),
-- tb_measure_id (unidade-base — D-PR1). NCM fica 'N' (o faturamento barra
-- sem ele — MISSING_NCM; o cliente pode apertar). FORA: id (MAX+1),
-- tb_institution_id (JWT), kind (P/M/C — domínio fechado do DTO e do CHECK ck_product_kind, migration 087), designações
-- e níveis adicionais (sub-rota própria). Chave do payload em setes-api
-- src/modules/merchandise/merchandise.dto.ts (MERCHANDISE_FIELD_PATHS).
INSERT INTO `tb_interface_has_field`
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
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'merchandise'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_field` x
                    WHERE x.`tb_interface_id` = i.`id` AND x.`field_name` = f.`field_name`);

-- Conferência (FALHA ALTO — molde do seed 64; gate socrático do delta da Rodada 4; D-PR74;
-- gates do PROD.E7.P1): o id 10 tem de ser o CATALOGAR (a tela Privilégios do Super cunha
-- por MAX+1 — um 10 nascido por lá antes deste seed ligaria os pares ao privilégio errado e
-- o app, que compara pelo NOME, esconderia o botão); a interface viva, os 6 pares (1, 2, 3,
-- 6, 10 e o CONFIGURAR 11) vivos e ativos, a config page_size e os 14 campos NOMEADOS têm de
-- existir, vivos. Cada termo é uma FALTA (nunca negativo): linha a mais não cancela falta.
SET @seed66_bad := (
  SELECT (SELECT COUNT(*) FROM `tb_privilege` WHERE `id` = 10 AND (BINARY `description` <> 'CATALOGAR' OR `deleted` <> 'N'))
       + (SELECT IF(COUNT(*) = 1, 0, 1) FROM `tb_interface` WHERE `i18n_key` = 'merchandise' AND `deleted` = 'N')
       + (SELECT 6 - COUNT(DISTINCT ip.`tb_privilege_id`)
            FROM `tb_interface` i
            JOIN `tb_interface_has_privilege` ip ON ip.`tb_interface_id` = i.`id` AND ip.`tb_privilege_id` IN (1, 2, 3, 6, 10, 11)
                 AND ip.`deleted` = 'N' AND ip.`active` = 'S'
           WHERE i.`i18n_key` = 'merchandise' AND i.`deleted` = 'N')
       + (SELECT 1 - COUNT(DISTINCT c.`name`)
            FROM `tb_interface` i
            JOIN `tb_interface_has_config` c ON c.`tb_interface_id` = i.`id` AND c.`name` = 'page_size' AND c.`deleted` = 'N'
           WHERE i.`i18n_key` = 'merchandise' AND i.`deleted` = 'N')
       + (SELECT 14 - COUNT(DISTINCT f.`field_name`)
            FROM `tb_interface` i
            JOIN `tb_interface_has_field` f ON f.`tb_interface_id` = i.`id` AND f.`deleted` = 'N'
                 AND f.`field_name` IN ('identifier', 'description', 'tb_category_id', 'tb_financial_plans_id', 'active', 'note',
                                        'tb_brand_id', 'ncm', 'cest', 'source', 'kind_tributary', 'tb_measure_id', 'tb_package_id', 'gtin')
           WHERE i.`i18n_key` = 'merchandise' AND i.`deleted` = 'N')
);
SET @seed66_check := IF(@seed66_bad = 0, 'DO 0', 'SELECT 1 FROM `SEED66_FALHOU_privilegio_interface_par_config_ou_campo_ausente`');
PREPARE seed66_check FROM @seed66_check;
EXECUTE seed66_check;
DEALLOCATE PREPARE seed66_check;
