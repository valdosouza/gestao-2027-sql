-- =====================================================================
-- Seed 87: no catálogo de campos, a tela 'users' aponta a credencial
-- setes-api:AUTH.E7.P2.T5 (D-CF6, D-AU5; ficha em D:\Vault\projetos\setes-api\
-- SUBJECT\ENTIDADE_UNICA\ficha-auth-e7-p2-escrita-de-acesso-sai.md §6 item 4).
-- A senha, o e-mail de login (a obrigatoriedade) e o ativo do usuário são da
-- auth-api: os campos 'email' e 'password' da tela 'users' passam de
-- tb_mailing / tb_user a tb_user_credential (o banco da auth-api). O setes-api
-- confere na 'users' só name_company e nick_trade; a auth-api, email,
-- password e active (D-CF6: um catálogo, cada API confere a parte que recebe).
-- Correção da base VIVA do que o seed 07 já gravou (o INSERT IGNORE do 07 não
-- altera linha existente; o 07 já nasce com o texto novo). Aplicado NA JANELA
-- (auth-api:AUTH.E2.P7), junto do código do setes-api que não confere mais
-- email/password/active.
-- A tela pela CHAVE (i18n_key 'users'), nunca pelo id. Idempotente: só muda
-- linha que ainda não aponta a credencial; não cria nem apaga linha. Executar
-- DEPOIS do 07.
-- =====================================================================

USE `setes_central`;

UPDATE `tb_interface_has_field` f
  JOIN `tb_interface` i ON i.`id` = f.`tb_interface_id` AND i.`i18n_key` = 'users' AND i.`deleted` = 'N'
   SET f.`table_name` = 'tb_user_credential', f.`updated_at` = NOW()
 WHERE f.`field_name` IN ('email', 'password')
   AND f.`table_name` <> 'tb_user_credential';

-- Conferência (FALHA ALTO — molde dos seeds 66, 82 e 86): a tela 'users' viva e única; os 2 campos NOMEADOS vivos e apontando a
-- tb_user_credential; nenhum deles (vivo) com outra tabela. Cada termo é uma FALTA (nunca negativo).
SET @seed87_bad := (
  SELECT (SELECT IF(COUNT(*) = 1, 0, 1) FROM `tb_interface` WHERE `i18n_key` = 'users' AND `deleted` = 'N')
       + (SELECT 2 - COUNT(DISTINCT f.`field_name`)
            FROM `tb_interface` i
            JOIN `tb_interface_has_field` f ON f.`tb_interface_id` = i.`id` AND f.`deleted` = 'N'
                 AND f.`field_name` IN ('email', 'password') AND f.`table_name` = 'tb_user_credential'
           WHERE i.`i18n_key` = 'users' AND i.`deleted` = 'N')
       + (SELECT COUNT(*)
            FROM `tb_interface` i
            JOIN `tb_interface_has_field` f ON f.`tb_interface_id` = i.`id` AND f.`deleted` = 'N'
                 AND f.`field_name` IN ('email', 'password') AND f.`table_name` <> 'tb_user_credential'
           WHERE i.`i18n_key` = 'users' AND i.`deleted` = 'N')
);
SET @seed87_check := IF(@seed87_bad = 0, 'DO 0', 'SELECT 1 FROM `SEED87_FALHOU_users_email_password_fora_da_credencial`');
PREPARE seed87_check FROM @seed87_check;
EXECUTE seed87_check;
DEALLOCATE PREPARE seed87_check;
