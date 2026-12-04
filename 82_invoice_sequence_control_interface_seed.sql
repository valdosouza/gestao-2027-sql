-- =====================================================================
-- Seed 82: interface 'invoice-sequence-control' (Controle de sequência de notas)
-- setes-api:NFE.E1.P6 (D-NE250, D-NE258, D-NE300 a D-NE303, Valdo 2026-12-03) —
-- ficha em D:\Vault\projetos\setes-api\SUBJECT\FATURAMENTO\
-- ficha-nfe-e1-p6-controle-de-sequencia-de-notas.md.
-- Tela de CONSULTA: o que o fisco registrou para cada número de nota
-- (autorizada, cancelada, denegada, inutilizada) e os que faltam.
-- Grupo "Vendas" (o de `orders` e `order-returns`); kind 'T' = vendável; sem
-- posição fixa (molde do seed 66). id DINÂMICO (MAX+1 — lição do seed 40;
-- nunca fixar id de interface).
-- Privilégio: só VISUALIZAR (6) — a tela só tem leitura (GET
-- /api/invoice-sequence-control, sob a guarda por roteador `gatedModule`).
-- Sem config e sem campo configurável: por isso SEM o par CONFIGURAR (D-PV25).
-- NENHUM vínculo com cliente: a tela só aparece no menu de quem tiver o
-- vínculo tb_institution_has_interface, dado pela tela de Estabelecimentos
-- quando o app tiver a tela (setes-app:NFE.E1.P3).
-- Idempotente por NOT EXISTS — nunca "INSERT" com IGNORE (D-PR74: o IGNORE
-- rebaixa erro a aviso e a linha some calada; a conferência do fim FALHA ALTO
-- se alguma linha não ficou gravada). Só acrescenta: não altera nem apaga nada.
-- Executar DEPOIS do 64 (privilégios das interfaces) e do script 77 (nomes
-- únicos do catálogo). O seed vai ao banco ANTES de o código subir
-- (cabeçalho de setes-api src/shared/auth/privilege-catalog.ts).
-- =====================================================================

USE `setes_central`;

INSERT INTO `tb_interface`
  (`id`, `group_default`, `i18n_key`, `description`, `kind`, `position`, `created_at`, `updated_at`, `deleted`)
SELECT (SELECT COALESCE(MAX(i2.`id`), 0) + 1 FROM `tb_interface` i2),
       'Vendas', 'invoice-sequence-control', 'Invoice Sequence Control', 'T', NULL, NOW(), NOW(), 'N'
 WHERE NOT EXISTS (SELECT 1 FROM `tb_interface`
                    WHERE `i18n_key` = 'invoice-sequence-control');   -- TODAS as linhas da chave, excluídas inclusive (script 77):
                                                                      -- chave excluída NÃO ganha linha nova — a conferência do fim falha alto

-- O par da tela: VISUALIZAR (6), ligado também pelo NOME (um 6 com outro nome não recebe par — a conferência falha alto).
INSERT INTO `tb_interface_has_privilege`
  (`tb_interface_id`, `tb_privilege_id`, `active`, `created_at`, `updated_at`, `deleted`)
SELECT i.`id`, p.`id`, 'S', NOW(), NOW(), 'N'
  FROM `tb_interface` i
  JOIN `tb_privilege` p ON p.`id` = 6 AND BINARY p.`description` = 'VISUALIZAR' AND p.`deleted` = 'N'
 WHERE i.`deleted` = 'N' AND i.`i18n_key` = 'invoice-sequence-control'
   AND NOT EXISTS (SELECT 1 FROM `tb_interface_has_privilege` x
                    WHERE x.`tb_interface_id` = i.`id` AND x.`tb_privilege_id` = p.`id`);

-- Conferência (FALHA ALTO — molde do seed 66): a interface viva, uma só, com o grupo, o tipo e a descrição daqui; o par
-- VISUALIZAR vivo e ativo. Cada termo é uma FALTA (nunca negativo): linha a mais não cancela falta.
SET @seed82_bad := (
  SELECT (SELECT IF(COUNT(*) = 1, 0, 1) FROM `tb_interface`
           WHERE `i18n_key` = 'invoice-sequence-control' AND `deleted` = 'N'
             AND `group_default` = 'Vendas' AND `kind` = 'T' AND `description` = 'Invoice Sequence Control')
       + (SELECT IF(COUNT(*) = 1, 0, 1) FROM `tb_interface` WHERE `i18n_key` = 'invoice-sequence-control')
       + (SELECT 1 - COUNT(DISTINCT ip.`tb_privilege_id`)
            FROM `tb_interface` i
            JOIN `tb_interface_has_privilege` ip ON ip.`tb_interface_id` = i.`id` AND ip.`tb_privilege_id` = 6
                 AND ip.`deleted` = 'N' AND ip.`active` = 'S'
            JOIN `tb_privilege` p ON p.`id` = ip.`tb_privilege_id` AND BINARY p.`description` = 'VISUALIZAR' AND p.`deleted` = 'N'
           WHERE i.`i18n_key` = 'invoice-sequence-control' AND i.`deleted` = 'N')
);
SET @seed82_check := IF(@seed82_bad = 0, 'DO 0', 'SELECT 1 FROM `SEED82_FALHOU_interface_ou_par_visualizar_ausente`');
PREPARE seed82_check FROM @seed82_check;
EXECUTE seed82_check;
DEALLOCATE PREPARE seed82_check;
