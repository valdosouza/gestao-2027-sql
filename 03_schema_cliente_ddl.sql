-- =====================================================================
-- Setes API — Fase 2: Gerenciamento Central
-- Script 03 — DDL do schema de cliente (setes_<schema>)
-- Rodar UMA VEZ POR CLIENTE, substituindo `setes_setes` pelo schema dele.
--
-- REGRA (sem duplicidade com setes_central): o schema do cliente contém
-- APENAS tabelas operacionais e de CONFIGURAÇÃO dele. Cadastro (entity/
-- company/person/address/phone/social_media/mailing), autenticação (user),
-- licenças (institution), catálogo de interfaces/privilégios e TODAS as
-- referências geográficas/fiscais vivem exclusivamente em setes_central.
-- setes-app Fase 1 (decisão 18): configuração por institution vive AQUI —
-- tb_institution_has_interface, tb_module, tb_module_has_interface,
-- tb_user_has_privilege (são escolhas/contrato do institution).
-- =====================================================================

CREATE DATABASE IF NOT EXISTS `setes_setes` DEFAULT CHARSET = utf8mb4;
USE `setes_setes`;

-- Customer: especialização local da entity central (herança por PK — decisão 1).
-- Fase 3 Rodada 4 (2026-07-16): consumer/by_pass_st MIGRARAM para
-- tb_entity_tax; wallet char(1) virou tb_payment_types_id (decisão 18 — UI
-- radiobox Sim/Não: "Sim" grava o id da forma "Carteira", autocreate).
-- UI: credit_status = radiobox [L]iberado / [B]loqueado.
CREATE TABLE IF NOT EXISTS `tb_customer` (
  `id`                  INT NOT NULL,
  `tb_institution_id`   INT NOT NULL,
  `tb_salesman_id`      INT DEFAULT NULL,
  `tb_carrier_id`       INT DEFAULT NULL,
  `credit_status`       CHAR(1) DEFAULT NULL,
  `credit_value`        DECIMAL(10,2) DEFAULT NULL,
  `tb_payment_types_id` INT NOT NULL DEFAULT 0,
  `multiplier`          DECIMAL(10,2) NOT NULL DEFAULT 1,
  `active`              CHAR(1) DEFAULT 'S',
  `created_at`          DATETIME DEFAULT NULL,
  `updated_at`          DATETIME DEFAULT NULL,
  `deleted`             CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_customer_institution` (`tb_institution_id`),
  KEY `idx_tb_customer_salesman` (`tb_salesman_id`),
  KEY `idx_tb_customer_carrier` (`tb_carrier_id`),
  CONSTRAINT `fk_tb_customer_carrier`
    FOREIGN KEY (`tb_carrier_id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_customer_entity`
    FOREIGN KEY (`id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)      -- cross-schema: entity vive na central
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_customer_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_customer_salesman`
    FOREIGN KEY (`tb_salesman_id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- =====================================================================
-- Fase 3 (Entidade Única) — decisões 11 e 12 do prompt_fase3_entidade_unica.md
-- Salesman e Carrier: especializações locais da entity central (herança por
-- PK compartilhada + institution). Versão canônica das tabelas do legado,
-- que vinham SEM PK no dump — no schema provisionado, a migration 005
-- realinha as FKs do baseline para setes_central.
-- =====================================================================

-- VÍNCULO/uso das formas de pagamento (Valdo, 2026-07-18): o catálogo é
-- CENTRAL (setes_central.tb_payment_types — o cliente inicia o cadastro,
-- reuso entre clientes); aqui fica o que a institution usa, com a
-- configuração operacional do vínculo (migration 012): enable (o cliente
-- não exclui a linha compartilhada — desabilita por um tempo), app_mobile,
-- bloqueios por situação do cliente, parcelas, TEF, Plano de Contas
-- (Resultado/Centro de Custo — referência por coluna SEM FK física,
-- DEFAULT 0 = não definido). A antiga usage_preference ('C'/'B'/'A') foi
-- APOSENTADA em 2026-09-03 (migration 038, D17 do contrato financeiro): o
-- destino caixa × banco vem do tb_settlement_rule.
CREATE TABLE IF NOT EXISTS `tb_institution_has_payment_types` (
  `tb_institution_id`           INT NOT NULL,
  `tb_payment_types_id`         INT NOT NULL,
  `enable`                      CHAR(1) NOT NULL DEFAULT 'S',
  `app_mobile`                  CHAR(1) NOT NULL DEFAULT 'N',
  `block_for_customer_blocked`  CHAR(1) NOT NULL DEFAULT 'N',
  `block_for_customer_no_limit` CHAR(1) NOT NULL DEFAULT 'N',
  `max_parcels`                 INT NOT NULL DEFAULT 1,
  `tef`                         CHAR(1) NOT NULL DEFAULT 'N',
  `tb_financial_plans_id_cre`   INT NOT NULL DEFAULT 0,
  `tb_financial_plans_id_deb`   INT NOT NULL DEFAULT 0,
  `created_at`          DATETIME DEFAULT NULL,
  `updated_at`          DATETIME DEFAULT NULL,
  `deleted`             CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_payment_types_id`),
  KEY `idx_ihpt_payment_types` (`tb_payment_types_id`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_ihpt_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_ihpt_payment_types`
    FOREIGN KEY (`tb_payment_types_id`)
    REFERENCES `setes_central`.`tb_payment_types` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- CONTRATO FINANCEIRO (Valdo, 2026-09-03 — migration 038;
-- prompt_contrato_financeiro_baixa_automatica.md D1–D22): POLÍTICA de
-- baixa automática da forma de pagamento — especialização do vínculo
-- acima (PK compartilhada = 1 contrato por forma, D2). A PRESENÇA do
-- contrato é o único gatilho da baixa no faturamento (D1/D9); sem contrato
-- o título nasce aberto. tb_bank_account_id 0 = caixa (exige caixa aberto)
-- / > 0 = conta corrente (sentinela sem FK física, como no statement);
-- fee_rate = taxa da operadora (débito no mesmo settled_code); payment_term
-- = dias até o dinheiro cair (dt_record = faturamento + prazo × parcela,
-- D12); expiration_date informativa (vencido = avisa e gera aberto, D11).
CREATE TABLE IF NOT EXISTS `tb_settlement_rule` (
  `tb_institution_id`   INT NOT NULL,
  `tb_payment_types_id` INT NOT NULL,
  `tb_bank_account_id`  INT NOT NULL DEFAULT 0,
  `fee_rate`            DECIMAL(5,2) NOT NULL DEFAULT 0.00,
  `payment_term`        INT NOT NULL DEFAULT 0,
  `expiration_date`     DATE DEFAULT NULL,
  `note`                TEXT DEFAULT NULL,
  `created_at`          DATETIME DEFAULT NULL,
  `updated_at`          DATETIME DEFAULT NULL,
  `deleted`             CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_payment_types_id`),
  CONSTRAINT `fk_fc_payment_type_link`
    FOREIGN KEY (`tb_institution_id`, `tb_payment_types_id`)
    REFERENCES `tb_institution_has_payment_types` (`tb_institution_id`, `tb_payment_types_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- BOLETO EMITIDO (Valdo, 2026-09-03 — migration 039; prompt_boleto_emitido.md
-- D1–D11): instrumento de cobrança de 1..N títulos. Família tb_bank_charge_*
-- (baseline 001) relida: tb_bank_charge_slip RENOMEADA tb_bank_charge_agreement
-- (= contratação/carteira configurada; + active D8, + our_number_next D3),
-- tb_bank_charge_ticket = carteira bancária, tb_bank_charge_kind = espécie
-- do documento. Cabeçalho IMUTÁVEL (taxas congeladas da config) + vínculo
-- boleto↔título SEM FK ao título (decisão 33) + eventos append-only
-- (E emitido, L liquidado, C cancelado, X estornado; S/G/A = canal, fora).
CREATE TABLE IF NOT EXISTS `tb_bank_slip` (
  `id`                          INT NOT NULL,
  `tb_institution_id`           INT NOT NULL,
  `tb_bank_charge_agreement_id` INT NOT NULL,
  `tb_bank_account_id`          INT NOT NULL,
  `tb_bank_charge_kind_id`      INT DEFAULT NULL,
  `our_number`                  VARCHAR(30) NOT NULL,
  `document_number`             VARCHAR(30) NOT NULL,
  `dt_emission`                 DATE NOT NULL,
  `dt_expiration`               DATE NOT NULL,
  `value`                       DECIMAL(10,2) NOT NULL,
  `accept`                      CHAR(1) DEFAULT NULL,
  `aliq_discount`               DECIMAL(10,2) DEFAULT NULL,
  `discount_value`              DECIMAL(10,2) DEFAULT NULL,
  `dt_discount_until`           DATE DEFAULT NULL,
  `aliq_interest`               DECIMAL(10,2) DEFAULT NULL,
  `aliq_late`                   DECIMAL(10,2) DEFAULT NULL,
  `value_late_min`              DECIMAL(10,2) DEFAULT NULL,
  `aliq_fine`                   DECIMAL(10,2) DEFAULT NULL,
  `value_fine`                  DECIMAL(10,2) DEFAULT NULL,
  `value_rate`                  DECIMAL(10,2) DEFAULT NULL,
  `instruction`                 TEXT DEFAULT NULL,
  `protest_days`                INT DEFAULT NULL,
  `protest_day_kind`            CHAR(1) DEFAULT NULL,
  `negativation_days`           INT DEFAULT NULL,
  `tb_user_id`                  INT DEFAULT NULL,
  `created_at`                  DATETIME DEFAULT NULL,
  `updated_at`                  DATETIME DEFAULT NULL,
  `deleted`                     CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_bank_slip_our_number` (`tb_institution_id`, `our_number`),
  KEY `idx_bank_slip_expiration` (`tb_institution_id`, `dt_expiration`),
  KEY `idx_bank_slip_counter` (`tb_institution_id`, `id`), -- MAX+1 pelo índice (migration 048, Q-G25)
  CONSTRAINT `fk_bank_slip_agreement`
    FOREIGN KEY (`tb_bank_charge_agreement_id`, `tb_institution_id`)
    REFERENCES `tb_bank_charge_agreement` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `tb_bank_slip_title` (
  `tb_institution_id` INT NOT NULL,
  `tb_bank_slip_id`   INT NOT NULL,
  `tb_order_id`       INT NOT NULL,
  `terminal`          INT NOT NULL DEFAULT 0,
  `parcel`            INT NOT NULL,
  `value`             DECIMAL(10,2) NOT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_bank_slip_id`, `tb_order_id`, `terminal`, `parcel`),
  KEY `idx_bank_slip_title_title` (`tb_institution_id`, `tb_order_id`, `terminal`, `parcel`),
  CONSTRAINT `fk_bank_slip_title_slip`
    FOREIGN KEY (`tb_bank_slip_id`, `tb_institution_id`)
    REFERENCES `tb_bank_slip` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `tb_bank_slip_event` (
  `tb_institution_id`  INT NOT NULL,
  `tb_bank_slip_id`    INT NOT NULL,
  `event`              INT NOT NULL,
  `kind`               CHAR(1) NOT NULL,
  `dt_record`          DATE NOT NULL,
  `source`             CHAR(1) NOT NULL DEFAULT 'M',
  `settled_code`       INT DEFAULT NULL,
  `tb_bank_account_id` INT DEFAULT NULL,
  `paid_value`         DECIMAL(10,2) DEFAULT NULL,
  `dt_expiration`      DATE DEFAULT NULL,
  `bank_code`          VARCHAR(10) DEFAULT NULL,
  `bank_message`       VARCHAR(100) DEFAULT NULL,
  `origin_event`       INT DEFAULT NULL,
  `note`               VARCHAR(255) DEFAULT NULL,
  `tb_user_id`         INT DEFAULT NULL,
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_bank_slip_id`, `event`),
  CONSTRAINT `fk_bank_slip_event_slip`
    FOREIGN KEY (`tb_bank_slip_id`, `tb_institution_id`)
    REFERENCES `tb_bank_slip` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;

-- ─── Onda 2 (Primeiro Cliente) — canal API da conta × apresentação do boleto ao banco
-- × voz do banco (migration 055, D-I1…D-I19, 2026-09-19). O boleto interno não muda.

-- A. O CANAL API da conta — "esta conta corrente fala com o seu banco por API".
-- Fato gerador: a habilitação da aplicação no portal do banco. Especialização por
-- PK de tb_bank_account (1 canal por conta), como tb_settlement_rule especializa o
-- vínculo. Pendurado na CONTA, não na carteira nem na forma (alerta §7 da fase):
-- N carteiras da mesma conta usam a MESMA credencial, e o mesmo canal servirá ao
-- extrato/saldo por API amanhã.
-- O que NÃO está aqui, por decisão (D-I3): client_secret, certificado e chave
-- privada — vivem em SECRETS_PATH pela peça @shared/secret-store, com caminho
-- derivado desta PK + ambiente. Provider = derivado do banco da conta
-- (tb_bank.number — D-I2); conta do header = number + number_dv (D-I14);
-- "webhook cadastrado" = estado REMOTO, consulta-se (nunca flag).
CREATE TABLE IF NOT EXISTS `tb_bank_account_channel` (
  `tb_bank_account_id` INT NOT NULL,
  `tb_institution_id`  INT NOT NULL,
  `environment`        CHAR(1) NOT NULL DEFAULT 'S' COMMENT 'S sandbox / P produção — a Onda 4 vira P',
  `client_id`          VARCHAR(100) DEFAULT NULL COMMENT 'Identificador público da aplicação OAuth (o secret NÃO é dado)',
  `inbound_token`      CHAR(48) NOT NULL COMMENT 'Chave que NÓS emitimos para o banco nos chamar (path do webhook) — precedente tb_sync_api_key',
  `active`             CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_bank_account_id`, `tb_institution_id`),
  UNIQUE KEY `uk_bank_channel_inbound` (`inbound_token`),
  CONSTRAINT `fk_bank_channel_account`
    FOREIGN KEY (`tb_bank_account_id`, `tb_institution_id`)
    REFERENCES `tb_bank_account` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;

-- B. A APRESENTAÇÃO do boleto ao banco — "um boleto foi apresentado ao banco para
-- registro". Fato gerador: o envio (POST emitir → codigoSolicitacao). 1 boleto × N
-- apresentações (`attempt`): FALHA_EMISSAO + retentativa = attempt 2 no MESMO
-- boleto, mesmo our_number (D16 da fase: nosso número sobrevive, o do banco muda).
-- Imutável após nascer, com UMA exceção deliberada (D-I6): os dados que o banco só
-- devolve na CONSULTA (nosso número do banco, linha digitável, código de barras,
-- Pix) são WRITE-ONCE — preenchidos de NULL para valor uma vez, nunca reescritos.
-- São atributos do instrumento registrado, imutáveis no banco também.
-- `environment` CONGELADO do canal no envio: o mesmo código em sandbox e produção
-- são universos diferentes. `request_code` UNIQUE por institution: toda notificação
-- entra por ela. NULL só quando o POST foi recusado sem código (a tentativa recusada
-- também é história).
CREATE TABLE IF NOT EXISTS `tb_bank_slip_registration` (
  `tb_institution_id` INT NOT NULL,
  `tb_bank_slip_id`   INT NOT NULL,
  `attempt`           INT NOT NULL COMMENT 'Sequência 1..N por boleto',
  `environment`       CHAR(1) NOT NULL COMMENT 'S/P congelado do canal no envio',
  `request_code`      VARCHAR(36) DEFAULT NULL COMMENT 'codigoSolicitacao do banco; NULL = POST recusado',
  `bank_our_number`   VARCHAR(11) DEFAULT NULL COMMENT 'nossoNumero DO BANCO (write-once)',
  `digitable_line`    VARCHAR(47) DEFAULT NULL COMMENT 'write-once',
  `barcode`           VARCHAR(44) DEFAULT NULL COMMENT 'write-once',
  `pix_copy_paste`    TEXT DEFAULT NULL COMMENT 'write-once',
  `pix_txid`          VARCHAR(35) DEFAULT NULL COMMENT 'write-once',
  `last_queried_at`   DATETIME DEFAULT NULL COMMENT 'Última consulta ao banco (throttle/rodízio da consulta ativa; migration 056); NULL = nunca',
  `tb_user_id`        INT DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_bank_slip_id`, `attempt`),
  UNIQUE KEY `uk_bank_slip_registration_request` (`tb_institution_id`, `request_code`),
  KEY `idx_bank_slip_registration_query` (`tb_institution_id`, `last_queried_at`),
  CONSTRAINT `fk_bank_slip_registration_slip`
    FOREIGN KEY (`tb_bank_slip_id`, `tb_institution_id`)
    REFERENCES `tb_bank_slip` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;

-- C. A VOZ do banco — "o banco disse algo sobre essa apresentação". Append-only,
-- uma linha por situação informada (webhook ou consulta). `kind` é a NOSSA leitura;
-- `bank_status` é a situação CRUA como o banco escreveu (a leitura pode mudar, o
-- que ele disse não). Situação desconhecida → o adaptador falha alto, não inventa.
-- `slip_event` = causa → efeito: o nº do evento L ou C em tb_bank_slip_event que
-- esta fala produziu (precedente tb_check_event.payment_event). NULL quando o
-- efeito não pôde acontecer (baixa recusada pelas nossas regras — D-I10): o fato do
-- terceiro nunca se perde, e é o NULL que torna a pendência visível na tela.
-- Idempotência por construção: a peça só grava quando (kind, dt_bank_status)
-- difere do último da apresentação; o UNIQUE é o cinto. Lock: o boleto (FOR UPDATE)
-- ANTES de ler o último evento — dois webhooks simultâneos serializam no boleto.
CREATE TABLE IF NOT EXISTS `tb_bank_slip_registration_event` (
  `tb_institution_id` INT NOT NULL,
  `tb_bank_slip_id`   INT NOT NULL,
  `attempt`           INT NOT NULL,
  `event`             INT NOT NULL,
  `kind`              CHAR(1) NOT NULL COMMENT 'S enviado · G registrado (A_RECEBER) · R recebido · M marcado recebido · A atrasado · P protesto · C cancelado no banco · V expirado · F falha (FALHA_EMISSAO / POST recusado) · K cancelamento pedido por nós · E efeito reaplicado (ato manual sobre R/C/V com efeito recusado — D-I25, migration 057)',
  `bank_status`       VARCHAR(30) DEFAULT NULL COMMENT 'Situação crua do banco',
  `dt_bank_status`    DATETIME DEFAULT NULL COMMENT 'dataHoraSituacao / dataSituacao',
  `source`            CHAR(1) NOT NULL COMMENT 'W webhook · Q consulta · P resposta direta ao nosso POST/cancelamento',
  `paid_value`        DECIMAL(10,2) DEFAULT NULL COMMENT 'valorTotalRecebido (R)',
  `paid_by`           CHAR(1) DEFAULT NULL COMMENT 'B boleto · X pix (origemRecebimento)',
  `slip_event`        INT DEFAULT NULL COMMENT 'Efeito produzido em tb_bank_slip_event (L ou C); NULL = pendência',
  `message`           VARCHAR(255) DEFAULT NULL,
  `tb_user_id`        INT DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_bank_slip_id`, `attempt`, `event`),
  UNIQUE KEY `uk_bank_slip_registration_event_status` (`tb_institution_id`, `tb_bank_slip_id`, `attempt`, `kind`, `dt_bank_status`),
  CONSTRAINT `fk_bank_slip_registration_event_reg`
    FOREIGN KEY (`tb_institution_id`, `tb_bank_slip_id`, `attempt`)
    REFERENCES `tb_bank_slip_registration` (`tb_institution_id`, `tb_bank_slip_id`, `attempt`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;

-- CHEQUE (Valdo, 2026-09-03 — migration 040; prompt_cheque_rastreabilidade.md
-- D1–D10 + D7a–c): título ao PORTADOR que substitui a dívida do cliente a
-- partir da baixa do faturamento (evento R). Cabeçalho IMUTÁVEL + história
-- append-only (R recebido · B depositado · D descontado · P usado em
-- pagamento · T retornado com reembolso · F retornado bom · V devolvido ·
-- X estornado). D5: UNIQUE identidade — cheque que volta é o MESMO registro.
CREATE TABLE IF NOT EXISTS `tb_check` (
  `id`                 INT NOT NULL,
  `tb_institution_id`  INT NOT NULL,
  `tb_bank_id`         INT NOT NULL,
  `agency`             VARCHAR(10) NOT NULL,
  `account`            VARCHAR(15) NOT NULL,
  `number`             VARCHAR(20) NOT NULL,
  `issuer`             VARCHAR(100) NOT NULL,
  `value`              DECIMAL(10,2) NOT NULL,
  `dt_check`           DATE NOT NULL,
  `kind`               CHAR(1) NOT NULL DEFAULT 'P',
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  UNIQUE KEY `uq_check_identity` (`tb_institution_id`, `tb_bank_id`, `agency`, `account`, `number`),
  KEY `idx_check_inst_id` (`tb_institution_id`, `id`) -- contador MAX+1 por institution (migration 041, Q-G5)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `tb_check_event` (
  `tb_institution_id`  INT NOT NULL,
  `tb_check_id`        INT NOT NULL,
  `event`              INT NOT NULL,
  `kind`               CHAR(1) NOT NULL,
  `dt_record`          DATE NOT NULL,
  `tb_entity_id`       INT DEFAULT NULL,
  `settled_code`       INT DEFAULT NULL,
  `payment_event`      INT DEFAULT NULL,
  `tb_order_id`        INT DEFAULT NULL,
  `terminal`           INT DEFAULT NULL,
  `parcel`             INT DEFAULT NULL,
  `tb_bank_account_id` INT DEFAULT NULL,
  `origin_event`       INT DEFAULT NULL,
  `note`               VARCHAR(255) DEFAULT NULL,
  `tb_user_id`         INT DEFAULT NULL,
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_check_id`, `event`),
  KEY `idx_check_event_order` (`tb_institution_id`, `tb_order_id`), -- plano do cancelamento / guarda de Baixas (migration 044, Q-G8)
  KEY `idx_check_event_code` (`tb_institution_id`, `settled_code`),  -- irmãos do grupo de recebimento
  CONSTRAINT `fk_check_event_check`
    FOREIGN KEY (`tb_check_id`, `tb_institution_id`)
    REFERENCES `tb_check` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;

-- ---------------------------------------------------------------------
-- História da NOTA FISCAL (migration 042 — prompt_cancelamento_nota.md
-- D3/D4/D5/D17 + parecer setes-conceito, 2026-09-08): a nota é um documento
-- com história; estado DERIVADO do último evento. E emitida (nasce no
-- faturamento, peça @shared/invoice) · C cancelada (motivo; origin_event =
-- o E desfeito) · reservados T A R D I (transmissão SEFAZ) — nunca 'X'.
-- Snapshot do fato no E: com D3 (pendente cancelada = soft-delete) + D5
-- (pedido refaturável) o cabeçalho tb_invoice é revivido e sobrescrito.
-- ---------------------------------------------------------------------
-- tb_order_stock_adjust (baseline 001) — acréscimo por migration (idempotente):
--   049: KEY idx_stock_adjust_number (tb_institution_id, number) — MAX+1 do nº do ajuste/devolução
--        pelo índice, cunhado sob o lock da institution (regra 7; A1 do re-score final).
ALTER TABLE `tb_order_stock_adjust`
  ADD KEY IF NOT EXISTS `idx_stock_adjust_number` (`tb_institution_id`, `number`);

-- tb_financial_payment (baseline 001 + 013/014) — acréscimo por migration (idempotente):
--   050: discount_value DECIMAL(10,2) — desconto concedido NESTA baixa em R$ (D-G28: % sobre o
--        SALDO EM ABERTO no ato, regra BX-10 do legado; nunca sobre o tag — empilhava em parciais).
--        Saldo em aberto = tag − Σ(pago − juros − multa + discount_value) das baixas vivas.
ALTER TABLE `tb_financial_payment`
  ADD COLUMN IF NOT EXISTS `discount_value` DECIMAL(10,2) NOT NULL DEFAULT 0.00
    COMMENT 'Desconto concedido NESTA baixa (R$) = saldo em aberto no ato x discount_aliquot (D-G28)'
    AFTER `discount_aliquot`;

-- tb_order_sale (baseline 001) — acréscimo por migration (idempotente):
--   048: KEY idx_order_sale_number (tb_institution_id, number) — MAX+1 do nº da venda pelo
--        índice, cunhado sob o lock da institution (regra 7 do PADROES_BANCO §9; Q-G25).
ALTER TABLE `tb_order_sale`
  ADD KEY IF NOT EXISTS `idx_order_sale_number` (`tb_institution_id`, `number`);

-- tb_invoice (baseline 001) — acréscimos por migration (idempotentes):
--   045: `number_seq` INT UNSIGNED GERADA (number numérico; não numérico → 0) + KEY
--        idx_invoice_number_seq (tb_institution_id, model, serie, deleted, number_seq) —
--        MAX+1 por modelo/série pelo índice (Q-G4 do cancelamento de nota, 2026-09-09).
ALTER TABLE `tb_invoice`
  ADD COLUMN IF NOT EXISTS `number_seq` INT UNSIGNED
    AS (IF(`number` REGEXP '^[0-9]{1,9}$', CAST(`number` AS UNSIGNED), 0)) STORED
    COMMENT 'number como inteiro (coluna gerada) — MAX+1 por modelo/série pelo índice (migration 045)';
ALTER TABLE `tb_invoice`
  ADD KEY IF NOT EXISTS `idx_invoice_number_seq` (`tb_institution_id`, `model`, `serie`, `deleted`, `number_seq`);

CREATE TABLE IF NOT EXISTS `tb_invoice_event` (
  `tb_institution_id` INT NOT NULL,
  `tb_invoice_id`     INT NOT NULL COMMENT 'tb_invoice.id (= id do pedido)',
  `terminal`          INT NOT NULL DEFAULT 0,
  `event`             INT NOT NULL,
  `kind`              CHAR(1) NOT NULL COMMENT 'E emitida · C cancelada. A voz do fisco NÃO entra aqui: vive em tb_invoice_<ramo>_transmission_event (D-N1, migration 058); nunca X',
  `dt_record`         DATE NOT NULL,
  `number`            VARCHAR(20) DEFAULT NULL COMMENT 'Snapshot do fato (E)',
  `serie`             VARCHAR(10) DEFAULT NULL,
  `model`             VARCHAR(2) DEFAULT NULL,
  `value`             DECIMAL(10,2) DEFAULT NULL,
  `origin_event`      INT DEFAULT NULL COMMENT 'C: o E desfeito',
  `note`              VARCHAR(255) DEFAULT NULL COMMENT 'C: motivo (obrigatório na peça)',
  `tb_user_id`        INT DEFAULT NULL COMMENT 'NULL = retroativo (autor desconhecido)',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_invoice_id`, `terminal`, `event`),
  CONSTRAINT `fk_invoice_event_invoice`
    FOREIGN KEY (`tb_invoice_id`, `tb_institution_id`, `terminal`)
    REFERENCES `tb_invoice` (`id`, `tb_institution_id`, `terminal`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
-- D-IB101/D-IB103 (migration 077 do setes-api): a última nota viva emitida pelo ERP web (evento E) — fronteira da opção de apuração do
-- IBS/CBS — em O(1) linhas lidas
ALTER TABLE `tb_invoice_event`
  ADD KEY IF NOT EXISTS `idx_invoice_event_issue` (`tb_institution_id`, `kind`, `deleted`, `dt_record`);

-- Ramo de SERVIÇO da nota (migration 020 = mínimo; 058 = colunas congeladas no
-- faturamento — um DPS declara UM serviço, D-N2; emitente/tomador ficam só no XML)
CREATE TABLE IF NOT EXISTS `tb_invoice_service` (
  `id`                 INT NOT NULL COMMENT 'tb_invoice.id (= id do pedido)',
  `tb_institution_id`  INT NOT NULL,
  `terminal`           INT NOT NULL DEFAULT 0,
  `total_value`        DECIMAL(10,2) DEFAULT NULL,
  `tb_service_list_id` VARCHAR(10) DEFAULT NULL COMMENT 'Subitem LC 116 (congelado)',
  `national_code`      CHAR(6) DEFAULT NULL COMMENT 'cTribNac congelado (da regra ou derivado)',
  `municipal_code`     VARCHAR(20) DEFAULT NULL COMMENT 'cTribMun congelado (da regra)',
  `tb_city_id`         INT DEFAULT NULL COMMENT 'Cidade de INCIDÊNCIA (da regra) — cLocPrestacao',
  `base_iss_value`     DECIMAL(10,2) DEFAULT NULL COMMENT 'Σ base de tb_order_item_issqn',
  `aliq_iss`           DECIMAL(10,2) DEFAULT NULL COMMENT 'Alíquota (%) da regra',
  `iss_value`          DECIMAL(10,2) DEFAULT NULL COMMENT 'Σ ISS de tb_order_item_issqn',
  `iss_withheld`       CHAR(1) NOT NULL DEFAULT 'N' COMMENT 'tpRetISSQN: S = retido pelo tomador (D-N8)',
  `liability`          CHAR(1) NOT NULL DEFAULT '1' COMMENT 'tribISSQN: 1 tributável · 2 imune · 3 exportação · 4 não incidência (D-N8)',
  `classification_code`  CHAR(6) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT 'cClassTrib congelado no faturamento (D-IB9; unicode_ci por coluna — D-IB25; migration 066)',
  `place_indicator_code` CHAR(6) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT 'cIndOp congelado no faturamento (D-IB9)',
  `nbs`                  CHAR(9) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT 'NBS congelada no faturamento (cNBS do DPS)',
  `dps_number`         INT DEFAULT NULL COMMENT 'nDPS — write-once, cunhado na 1ª transmissão (D-N3)',
  `description`        TEXT DEFAULT NULL COMMENT 'xDescServ montado dos itens no faturamento',
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`, `terminal`),
  KEY `updated_at` (`updated_at`),
  KEY `idx_invoice_service_dps` (`tb_institution_id`, `dps_number`),
  CONSTRAINT `fk_tb_invoice_service_invoice` FOREIGN KEY (`id`, `tb_institution_id`, `terminal`)
    REFERENCES `tb_invoice` (`id`, `tb_institution_id`, `terminal`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  -- formato das colunas congeladas (D-IB26; migration 066 passo 4 — snapshot sem FK, servidor sem modo estrito)
  CONSTRAINT `ck_invoice_service_classification_code` CHECK (`classification_code` IS NULL OR `classification_code` REGEXP '^[0-9]{6}$'),
  CONSTRAINT `ck_invoice_service_place_indicator_code` CHECK (`place_indicator_code` IS NULL OR `place_indicator_code` REGEXP '^[0-9]{6}$'),
  CONSTRAINT `ck_invoice_service_nbs` CHECK (`nbs` IS NULL OR `nbs` REGEXP '^[0-9]{9}$'),
  -- a DECLARAÇÃO IBS/CBS é um TRIO (D-IB62/D-IB71; migration 070): par do grupo completo ou nenhum; grupo exige NBS (E0322)
  CONSTRAINT `ck_invoice_service_ibscbs_pair` CHECK ((`classification_code` IS NULL) = (`place_indicator_code` IS NULL)),
  CONSTRAINT `ck_invoice_service_ibscbs_requires_nbs` CHECK (`classification_code` IS NULL OR `nbs` IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Habilitação do EMISSOR (Onda 3 NFS-e / NF-e, migration 058 — D-E1/D-N4): UMA
-- linha por MODELO (SE · 55 · 65); autoridade DERIVADA do modelo; segredos (A1 em
-- PEM) no cofre por ambiente (secret-store owner establishment); habilitado =
-- presença + certificado válido (D-E4). Série = contador do emissor por modelo (D-E2).
CREATE TABLE IF NOT EXISTS `tb_establishment_issuer` (
  `tb_institution_id` INT NOT NULL COMMENT 'O emissor É a institution',
  `model`             VARCHAR(2) NOT NULL COMMENT 'SE · 55 · 65 (domínio de tb_invoice.model)',
  `environment`       CHAR(1) NOT NULL DEFAULT 'H' COMMENT 'H produção restrita/homologação · P produção',
  `serie`             VARCHAR(5) NOT NULL DEFAULT '1' COMMENT 'Série do documento deste modelo (DPS: 00001–49999)',
  `dps_last_number`   INT NOT NULL DEFAULT 0 COMMENT 'Último nDPS cunhado pelo emissor SE (D-N18, migration 060) — contínuo mesmo trocando a série',
  `tb_user_id`        INT DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `model`),
  CONSTRAINT `fk_establishment_issuer_institution` FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Transmissão do DPS (conceito B da Onda 3): 1 ramo de serviço × N tentativas;
-- environment CONGELADO; dps_id/access_key/nfse_number/dh_proc WRITE-ONCE;
-- last_queried_at = "nós olhamos o fisco". XML autorizado em STORAGE_PATH.
CREATE TABLE IF NOT EXISTS `tb_invoice_service_transmission` (
  `tb_institution_id` INT NOT NULL,
  `tb_invoice_id`     INT NOT NULL,
  `terminal`          INT NOT NULL DEFAULT 0,
  `attempt`           INT NOT NULL COMMENT 'Sequência 1..N por nota',
  `environment`       CHAR(1) NOT NULL COMMENT 'H/P congelado da habilitação no envio',
  `invoice_event`     INT DEFAULT NULL COMMENT 'Evento E da nota (vida) a que a tentativa pertence — D-N27 (061)',
  `dps_id`            VARCHAR(45) DEFAULT NULL COMMENT 'infDPS/@Id — nosso, nasce no envio',
  `access_key`        VARCHAR(50) DEFAULT NULL COMMENT 'Chave de acesso da NFS-e — do fisco, write-once',
  `nfse_number`       VARCHAR(13) DEFAULT NULL COMMENT 'nNFSe — do fisco, write-once',
  `dh_proc`           DATETIME DEFAULT NULL COMMENT 'dhProc da autorização — write-once',
  `last_queried_at`   DATETIME DEFAULT NULL COMMENT 'Última consulta ao fisco; NULL = nunca',
  `tb_user_id`        INT DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_invoice_id`, `terminal`, `attempt`),
  KEY `idx_invoice_service_transmission_dps` (`tb_institution_id`, `dps_id`),          -- 059: nDPS do ramo reusado em toda tentativa (D-N3) — não é UNIQUE
  UNIQUE KEY `uk_invoice_service_transmission_key` (`tb_institution_id`, `access_key`),
  KEY `idx_invoice_service_transmission_query` (`tb_institution_id`, `last_queried_at`),
  CONSTRAINT `fk_invoice_service_transmission_invoice` FOREIGN KEY (`tb_invoice_id`, `tb_institution_id`, `terminal`)
    REFERENCES `tb_invoice` (`id`, `tb_institution_id`, `terminal`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Voz do FISCO sobre a transmissão (conceito C, append-only): S enviado · A
-- autorizada · R rejeitada · C cancelada · K cancelamento em voo · F falha;
-- invoice_event = causa → efeito (C local); idempotência por (kind, dh).
CREATE TABLE IF NOT EXISTS `tb_invoice_service_transmission_event` (
  `tb_institution_id` INT NOT NULL,
  `tb_invoice_id`     INT NOT NULL,
  `terminal`          INT NOT NULL DEFAULT 0,
  `attempt`           INT NOT NULL,
  `event`             INT NOT NULL COMMENT 'Sequência 1..N por tentativa',
  `kind`              CHAR(1) NOT NULL COMMENT 'S enviado · A autorizada · R rejeitada · C cancelada · K cancelamento em voo · F falha explícita · N pedido de cancelamento não consta no fisco (segue autorizada — D-N17)',
  `authority_code`    VARCHAR(10) DEFAULT NULL COMMENT 'Código cru do fisco: E0xxx/HTTP nas rejeições · na voz C, o tipo do evento de cancelamento (101101 · 105102 substituição · 105104 · 305101 — D-F71, 067)',
  `message`           VARCHAR(255) DEFAULT NULL,
  `dh`                DATETIME DEFAULT NULL COMMENT 'Data/hora informada pelo fisco',
  `source`            CHAR(1) NOT NULL COMMENT 'P resposta direta · Q consulta',
  `invoice_event`     INT DEFAULT NULL COMMENT 'Efeito produzido em tb_invoice_event (C); NULL = sem efeito ou pendência',
  `tb_user_id`        INT DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_invoice_id`, `terminal`, `attempt`, `event`),
  UNIQUE KEY `uk_invoice_service_transmission_event_dh` (`tb_institution_id`, `tb_invoice_id`, `terminal`, `attempt`, `kind`, `dh`),
  CONSTRAINT `ck_invoice_service_transmission_event_cancel_code`                   -- 067 (D-F71): domínio do código na voz C
    CHECK (`kind` <> 'C' OR `authority_code` IS NULL OR `authority_code` IN ('101101', '105102', '105104', '305101')),
  CONSTRAINT `fk_invoice_service_transmission_event_tx` FOREIGN KEY (`tb_institution_id`, `tb_invoice_id`, `terminal`, `attempt`)
    REFERENCES `tb_invoice_service_transmission` (`tb_institution_id`, `tb_invoice_id`, `terminal`, `attempt`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- "Manter a nota" (067 — Rodada 13 das APIs fiscais, D-F67/D-F72/D-F73/D-F74): a NFS-e foi cancelada por
-- SUBSTITUIÇÃO no fisco (e105102, fora do produto) e o humano decide NÃO cancelar a nota no ERP. Fato da NOTA
-- (a voz é do fisco, a decisão é de uma pessoa); uma decisão por (nota, chave); motivo e autor obrigatórios.
CREATE TABLE IF NOT EXISTS `tb_invoice_cancel_waiver` (
  `tb_institution_id` INT NOT NULL,
  `tb_invoice_id`     INT NOT NULL COMMENT 'tb_invoice.id (= id do pedido)',
  `terminal`          INT NOT NULL DEFAULT 0,
  `access_key`        VARCHAR(50) NOT NULL COMMENT 'Chave da NFS-e cancelada por SUBSTITUIÇÃO no fisco (a transmissão que a detém)',
  `reason`            VARCHAR(255) NOT NULL COMMENT 'Motivo de manter a nota (obrigatório — D-F73)',
  `tb_user_id`        INT NOT NULL COMMENT 'Quem decidiu (privilégio CANCELAR do ramo — D-F72)',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_invoice_id`, `terminal`, `access_key`),
  CONSTRAINT `ck_invoice_cancel_waiver_access_key`                                 -- 089 (D-CJ4 + D-CJ36): tamanho e forma BINÁRIA
    CHECK (CHAR_LENGTH(`access_key`) IN (44, 50) AND `access_key` COLLATE utf8mb4_bin REGEXP '^[0-9A-Z]{44}([0-9A-Z]{6})?$'),
  CONSTRAINT `fk_invoice_cancel_waiver_invoice` FOREIGN KEY (`tb_invoice_id`, `tb_institution_id`, `terminal`)
    REFERENCES `tb_invoice` (`id`, `tb_institution_id`, `terminal`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- VÍNCULO/uso de Marca/Embalagem/Medida (revisão do sincronizador, D5/D17 —
-- Valdo 2026-07-19; migration 018 realinha o baseline): catálogos CENTRAIS
-- (setes_central.tb_brand/tb_package/tb_measure, dedupe por descrição na
-- aplicação), aqui fica o que a institution usa — active = desabilitar sem
-- excluir a linha compartilhada. Molde: tb_institution_has_payment_types.
CREATE TABLE IF NOT EXISTS `tb_institution_has_brand` (
  `tb_institution_id` INT NOT NULL,
  `tb_brand_id`       INT NOT NULL,
  `active`            CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_brand_id`),
  KEY `idx_ihb_brand` (`tb_brand_id`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_ihb_institution` FOREIGN KEY (`tb_institution_id`) REFERENCES `setes_central`.`tb_institution` (`id`) ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_ihb_brand` FOREIGN KEY (`tb_brand_id`) REFERENCES `setes_central`.`tb_brand` (`id`) ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_institution_has_package` (
  `tb_institution_id` INT NOT NULL,
  `tb_package_id`     INT NOT NULL,
  `active`            CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_package_id`),
  KEY `idx_ihp_package` (`tb_package_id`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_ihp_institution` FOREIGN KEY (`tb_institution_id`) REFERENCES `setes_central`.`tb_institution` (`id`) ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_ihp_package` FOREIGN KEY (`tb_package_id`) REFERENCES `setes_central`.`tb_package` (`id`) ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_institution_has_measure` (
  `tb_institution_id` INT NOT NULL,
  `tb_measure_id`     INT NOT NULL,
  `active`            CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_measure_id`),
  KEY `idx_ihm_measure` (`tb_measure_id`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_ihm_institution` FOREIGN KEY (`tb_institution_id`) REFERENCES `setes_central`.`tb_institution` (`id`) ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_ihm_measure` FOREIGN KEY (`tb_measure_id`) REFERENCES `setes_central`.`tb_measure` (`id`) ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Categorias de produtos e serviços (Valdo, 2026-07-18): cadastro POR
-- institution (PK composta; id MAX+1 por institution na aplicação).
-- kind: 'P' = produto, 'S' = serviço. KEY updated_at = sync incremental.
-- Substitui a tb_category legada do baseline (migration 009 realinha).
-- Categorias PADRÃO "Produtos" (P) e "Serviços" (S) = DADO da migration 073 do
-- setes-api (roda em todo schema e no onboarding; só estabelecimento cujo
-- catálogo é da WEB — tb_institution.source_kind W ou P, D-PR47; o L recebe as
-- suas no ato "encerrar a transição", D-PR48 — cadastro de produtos,
-- Q-PR38'/Q-PR49, Rodada 7). O canônico não carrega dado.
CREATE TABLE IF NOT EXISTS `tb_category` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `description`       VARCHAR(100) NOT NULL,
  `posit_level`       VARCHAR(40) DEFAULT NULL,
  `kind`              CHAR(1) DEFAULT NULL,
  `active`            CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_category_institution` (`tb_institution_id`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_tb_category_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- PLANO DE CONTAS (Valdo, 2026-07-18): 2º cadastro em ÁRVORE (posit_level
-- materializado, porta do reg_plano_contas.pas), POR institution.
-- source_ = Natureza C/D; kind = Tipo C(usto)/R(esultado);
-- cluster = Nível S(intética)/A(nalítica). Substitui a versão legada do
-- baseline (migration 010 realinha).
CREATE TABLE IF NOT EXISTS `tb_financial_plans` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `posit_level`       VARCHAR(50) NOT NULL,
  `description`       VARCHAR(100) NOT NULL,
  `source_`           CHAR(1) NOT NULL DEFAULT 'C',
  `kind`              CHAR(1) NOT NULL DEFAULT 'C',
  `cluster`           CHAR(1) NOT NULL DEFAULT 'S',
  `active`            CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_financial_plans_institution` (`tb_institution_id`),
  KEY `source_` (`source_`),
  KEY `kind` (`kind`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_tb_financial_plans_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Papel COLABORADOR (onda 2 da Entidade Única — hierarquia de papéis,
-- decisão 16 do Framework de Configurações): herança por PK em dois níveis
-- (tb_salesman.id = tb_collaborator.id = tb_entity.id). Colaborador pode
-- ser só administrativo; todo vendedor É colaborador — a PRECEDÊNCIA
-- (criar salesman exige colaborador) será instituída na APLICAÇÃO quando o
-- cadastro de salesman nascer (FK física avaliada no revisar-ddl da onda —
-- schemas com salesman sincronizado do legado inviabilizam a FK agora).
-- Campos reescritos do legado (tblCollaborator.pas — typo fahters_name
-- corrigido para fathers_name; mapeamento fica na revisão do sync).
CREATE TABLE IF NOT EXISTS `tb_collaborator` (
  `id`                   INT NOT NULL,
  `tb_institution_id`    INT NOT NULL,
  `active`               CHAR(1) NOT NULL DEFAULT 'S',
  `dt_admission`         DATE DEFAULT NULL,
  `dt_resignation`       DATE DEFAULT NULL,
  `salary`               DECIMAL(10,2) DEFAULT NULL,
  `fathers_name`         VARCHAR(100) DEFAULT NULL,
  `mothers_name`         VARCHAR(100) DEFAULT NULL,
  `vote_number`          VARCHAR(20) DEFAULT NULL,
  `vote_zone`            VARCHAR(10) DEFAULT NULL,
  `vote_section`         VARCHAR(10) DEFAULT NULL,
  `military_certificate` VARCHAR(30) DEFAULT NULL,
  `pis`                  VARCHAR(20) DEFAULT NULL,
  `created_at`           DATETIME DEFAULT NULL,
  `updated_at`           DATETIME DEFAULT NULL,
  `deleted`              CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_collaborator_institution` (`tb_institution_id`),
  CONSTRAINT `fk_tb_collaborator_entity`
    FOREIGN KEY (`id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_collaborator_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_salesman` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `active`            CHAR(1) NOT NULL DEFAULT 'N',
  `aliq_kickback`     DECIMAL(10,2) DEFAULT NULL,
  `kickback_product`  CHAR(1) DEFAULT NULL,
  `flex_value`        DECIMAL(10,2) NOT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_salesman_institution` (`tb_institution_id`),
  CONSTRAINT `fk_tb_salesman_entity`
    FOREIGN KEY (`id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_salesman_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_carrier` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `active`            CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_carrier_institution` (`tb_institution_id`),
  CONSTRAINT `fk_tb_carrier_entity`
    FOREIGN KEY (`id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_carrier_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Papel FORNECEDOR (Onda 3 da Entidade Única, D2 — 2026-08-03): estava só
-- no baseline (fora do realinhamento da migration 005); entra no canônico
-- alinhado aos irmãos (migration 022 realinha schemas existentes). O papel
-- não tem campo próprio no legado (tblProvider.pas = só active).
CREATE TABLE IF NOT EXISTS `tb_provider` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `active`            CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_provider_institution` (`tb_institution_id`),
  CONSTRAINT `fk_tb_provider_entity`
    FOREIGN KEY (`id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_provider_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- =====================================================================
-- Fase 3 Rodada 4 (decisões 14–17): TRIBUTAÇÃO por relação comercial
-- (entity × institution) — QUALQUER entidade pode precisar de tributação
-- para receber notas, não só clientes. Fonte ÚNICA: os campos fiscais
-- saíram de setes_central.tb_company (decisão 16). Instruções de UI por
-- campo em setes-api/src/migrations/sql/006_entity_tax.sql.
-- =====================================================================

CREATE TABLE IF NOT EXISTS `tb_entity_tax` (
  `id`                         INT NOT NULL,
  `tb_institution_id`          INT NOT NULL,
  `consumer`                   CHAR(1) DEFAULT 'N',       -- UI: radiobox S/N
  `tax_regime`                 VARCHAR(100) DEFAULT NULL, -- UI: dropdown canônico (1 Simples, 2 Simples excesso, 3 Lucro Real, 3 Lucro Presumido)
  `simples_regime`             CHAR(1) DEFAULT NULL,      -- opSimpNac da DPS: 1 não optante · 2 MEI · 3 ME/EPP (migration 058, D-E3/D-E23)
  `simples_assessment`         CHAR(1) DEFAULT NULL,      -- regApTribSN da DPS (só opSimpNac 3, OBRIGATÓRIO — Q-N36/E0166): 1 tudo pelo SN · 2 ISSQN por fora · 3 tudo por fora; NULL fora do regime 3 (migration 062, D-N19a)
  `simples_total_tax_aliquot`  DECIMAL(5,2) DEFAULT NULL, -- pTotTribSN da DPS (só opSimpNac 3, OBRIGATÓRIO — Q-N37/E0712): % aproximado da alíquota efetiva do Simples (DAS) (migration 063)
  `special_tax_regime`         CHAR(1) DEFAULT NULL,      -- regEspTrib da DPS 0..6 (CRET do legado) — fato do EMITENTE
  `cnae`                       VARCHAR(7) DEFAULT NULL,   -- CNAE principal — fato do emitente
  `by_pass_st`                 CHAR(1) DEFAULT 'N',       -- UI: checkbox S/N
  `ind_ie_dest`                CHAR(1) DEFAULT NULL,      -- UI: dropdown 1/2/9 (NFe)
  `iss_exigibilidade`          CHAR(2) DEFAULT NULL,      -- UI: dropdown 01..07 (códigos do legado — decisão 15)
  `iss_process_nr`             VARCHAR(25) DEFAULT NULL,
  `iss_retido`                 CHAR(1) DEFAULT 'N',       -- UI: radiobox S/N
  `iss_ind_inc_fiscal`         CHAR(1) DEFAULT 'N',       -- UI: radiobox S/N
  `auto_send_invoice`          CHAR(1) DEFAULT 'N',       -- UI: checkbox S/N
  `auto_send_invoice_just_xml` CHAR(1) DEFAULT 'N',       -- UI: checkbox S/N
  `created_at`                 DATETIME DEFAULT NULL,
  `updated_at`                 DATETIME DEFAULT NULL,
  `deleted`                    CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_entity_tax_institution` (`tb_institution_id`),
  CONSTRAINT `fk_tb_entity_tax_entity`
    FOREIGN KEY (`id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_entity_tax_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- =====================================================================
-- Fase IBS/CBS, D-IB99/D-IB100 (migration 077 do setes-api — prompt_fase_ibs_cbs.md §14):
-- OPÇÃO de apuração do IBS/CBS do Simples (regApIBSCBSSN da NT 009), DATADA por
-- estabelecimento. Peça própria (fato gerador = opção CGSN 194, semestral); o resto
-- do enquadramento do emitente segue em tb_entity_tax. Sem linha = 1 (D-IB1, sem
-- backfill); sem valid_until (a linha seguinte fecha a anterior); só linha FUTURA
-- muda — regra na peça @shared/ibscbs-assessment.
-- =====================================================================
CREATE TABLE IF NOT EXISTS `tb_establishment_ibscbs_assessment` (
  `tb_institution_id` INT NOT NULL,
  `valid_from`        DATE NOT NULL,          -- data de efeito da opção (competência a partir da qual vale)
  `assessment`        CHAR(1) NOT NULL,       -- 1 IBS e CBS pelo SN · 2 CBS pelo SN e IBS pelo regular · 3 ambos pelo regular
  `tb_user_id`        INT NOT NULL,           -- quem registrou a opção
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `valid_from`),
  CONSTRAINT `fk_establishment_ibscbs_assessment_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `ck_establishment_ibscbs_assessment` CHECK (`assessment` COLLATE utf8mb4_bin IN ('1', '2', '3'))
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- =====================================================================
-- setes-app Fase 1 (Fundação) — prompt_fase1_fundacao.md
-- Configuração por institution no schema do cliente (decisão 18).
-- Catálogo (tb_interface/tb_privilege) permanece na central — FKs cross-schema.
-- =====================================================================

-- Contrato comercial: interfaces liberadas para o cliente (decisões 17 e 18).
-- Escrita feita pelo módulo Super via institutionId alvo (decisão 23).
-- Coexiste com setes_central.tb_feature_flag (gate técnico de módulos da API — decisão 17).
CREATE TABLE IF NOT EXISTS `tb_institution_has_interface` (
  `tb_institution_id` INT NOT NULL,
  `tb_interface_id`   INT NOT NULL,
  `active`            CHAR(1) DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`,`tb_interface_id`),
  KEY `idx_ihi_interface` (`tb_interface_id`),
  CONSTRAINT `fk_ihi_to_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_ihi_to_interface`
    FOREIGN KEY (`tb_interface_id`)
    REFERENCES `setes_central`.`tb_interface` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Módulos definidos pelo cliente (menu vertical do shell — decisão 18).
-- id gerado pela aplicação (decisão 7 da Fase 2 — sem AUTO_INCREMENT).
-- Módulo de Menus 2026-08-04 (prompt_modulo_menus.md D3/D4 + migration 023):
-- position = ordem no menu; image_icon = NOME de ícone Material (o app
-- renderiza pelo nome); link_name legado DROPADA.
CREATE TABLE IF NOT EXISTS `tb_module` (
  `id`          INT NOT NULL,
  `description` VARCHAR(100) DEFAULT NULL,
  `position`    INT DEFAULT NULL,
  `image_icon`  VARCHAR(50) DEFAULT NULL,
  `created_at`  DATETIME DEFAULT NULL,
  `updated_at`  DATETIME DEFAULT NULL,
  `deleted`     CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Detail do módulo: interfaces incluídas (Master-Detail — decisão 18).
-- Uma interface pode estar em mais de um módulo (prompt, seção G).
-- position (D3): a ordem do array do PUT é a ordem das telas no menu.
CREATE TABLE IF NOT EXISTS `tb_module_has_interface` (
  `tb_module_id`    INT NOT NULL,
  `tb_interface_id` INT NOT NULL,
  `active`          CHAR(1) DEFAULT NULL,
  `position`        INT DEFAULT NULL,
  `created_at`      DATETIME DEFAULT NULL,
  `updated_at`      DATETIME DEFAULT NULL,
  `deleted`         CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_module_id`,`tb_interface_id`),
  KEY `idx_mhi_interface` (`tb_interface_id`),
  CONSTRAINT `fk_mhi_to_module`
    FOREIGN KEY (`tb_module_id`)
    REFERENCES `tb_module` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_mhi_to_interface`
    FOREIGN KEY (`tb_interface_id`)
    REFERENCES `setes_central`.`tb_interface` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Privilégios do usuário por interface (decisão 18; alimenta GET /api/core/menus
-- e os botões Inserir/Alterar/Excluir — decisão 21). POR ESTABELECIMENTO (D-GE3,
-- migration 076 do setes-api): a institution está na chave — a concessão da matriz
-- nunca vale na filial do mesmo schema (decisão 10 da Fase 2).
CREATE TABLE IF NOT EXISTS `tb_user_has_privilege` (
  `tb_user_id`        INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `tb_interface_id`   INT NOT NULL,
  `tb_privilege_id` INT NOT NULL,
  `active`          CHAR(1) DEFAULT NULL,
  `created_at`      DATETIME DEFAULT NULL,
  `updated_at`      DATETIME DEFAULT NULL,
  `deleted`         CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_user_id`,`tb_institution_id`,`tb_interface_id`,`tb_privilege_id`),
  KEY `idx_uhp_interface` (`tb_interface_id`),
  KEY `idx_uhp_privilege` (`tb_privilege_id`),
  KEY `idx_uhp_institution` (`tb_institution_id`),
  CONSTRAINT `fk_uhpriv_to_user`
    FOREIGN KEY (`tb_user_id`)
    REFERENCES `setes_central`.`tb_user` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_uhpriv_to_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_uhpriv_to_interface`
    FOREIGN KEY (`tb_interface_id`)
    REFERENCES `setes_central`.`tb_interface` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_uhpriv_to_privilege`
    FOREIGN KEY (`tb_privilege_id`)
    REFERENCES `setes_central`.`tb_privilege` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Especialização de campos por institution (setes-app Fase 2 campos
-- configuráveis, decisões 2, 5 e 12): o cliente só APERTA o baseline técnico
-- do catálogo (setes_central.tb_interface_has_field) — nunca afrouxa.
-- required NULL = herda o catálogo; field_caption NULL = i18n padrão do app;
-- mask NULL = sem máscara custom (padrão técnico: # = dígito, A = letra,
-- demais literais — decisão 16). Editada pelo painel Sistema/Admin (decisão 6).
CREATE TABLE IF NOT EXISTS `tb_institution_has_field` (
  `tb_institution_id` INT NOT NULL,
  `tb_interface_id`   INT NOT NULL,
  `field_name`        VARCHAR(100) NOT NULL,
  `field_caption`     VARCHAR(100) DEFAULT NULL,
  `required`          CHAR(1) DEFAULT NULL,
  `mask`              VARCHAR(50) DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`,`tb_interface_id`,`field_name`),
  KEY `idx_inhf_field` (`tb_interface_id`,`field_name`),
  CONSTRAINT `fk_inhf_to_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_inhf_to_field`
    FOREIGN KEY (`tb_interface_id`,`field_name`)
    REFERENCES `setes_central`.`tb_interface_has_field` (`tb_interface_id`,`field_name`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- VALORES de configuração escolhidos pelo cliente (Framework de
-- Configurações do Sistema, decisões 2 e 4) sobre o catálogo
-- setes_central.tb_interface_has_config. Só grava o que DIVERGE do default
-- do catálogo — a tela sempre mostra o efetivo (default com override por
-- cima). Resolução: usuário → institution → default.
-- tb_user_id = 0 (sentinel) = valor da institution; >0 = override do
-- usuário (permitido apenas quando o catálogo marca scope='U').
CREATE TABLE IF NOT EXISTS `tb_institution_has_config` (
  `tb_institution_id` INT NOT NULL,
  `tb_interface_id`   INT NOT NULL,
  `name`              VARCHAR(50) NOT NULL,
  `tb_user_id`        INT NOT NULL DEFAULT 0,
  `content`           VARCHAR(100) NOT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`,`tb_interface_id`,`name`,`tb_user_id`),
  KEY `idx_inhc_config` (`tb_interface_id`,`name`),
  CONSTRAINT `fk_inhc_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_inhc_config`
    FOREIGN KEY (`tb_interface_id`,`name`)
    REFERENCES `setes_central`.`tb_interface_has_config` (`tb_interface_id`,`name`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- =====================================================================
-- Módulo Software House / Ordem de Serviço (Valdo, 2026-07-18 — prompt
-- FECHADO Infra-IA/setes-api/prompt_modulo_software_house.md; migration 013)
-- =====================================================================

-- Contrato de serviços por cliente (D1/D9; DP3: mensalidade = SUM dos
-- itens). payment_day é informativo (4.2); o vencimento do faturamento é
-- DECIDIDO PELO USUÁRIO na tela (DP1 — 5º dia útil é só o default).
CREATE TABLE IF NOT EXISTS `tb_contract` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `tb_customer_id`    INT NOT NULL,
  `dt_start`          DATE NOT NULL,
  `dt_end`            DATE DEFAULT NULL,
  `payment_day`       INT NOT NULL DEFAULT 5,
  -- D14 (2026-09-13): a forma combinada com o cliente. NULL = informar no
  -- faturamento. A PRESENÇA decide; sem FK (a forma é central e o habilitado
  -- é o vínculo institution×forma — regra da peça assertPaymentRules).
  `tb_payment_types_id` INT DEFAULT NULL,
  `active`            CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_tb_contract_customer` (`tb_institution_id`, `tb_customer_id`, `active`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_tb_contract_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_contract_customer`
    FOREIGN KEY (`tb_customer_id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- N produtos por contrato (D9) com valor MENSAL por produto (DP3).
CREATE TABLE IF NOT EXISTS `tb_contract_item` (
  `tb_contract_id`    INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `tb_product_id`     INT NOT NULL,
  `value`             DECIMAL(10,2) NOT NULL DEFAULT 0,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_contract_id`, `tb_institution_id`, `tb_product_id`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_tb_contract_item_contract`
    FOREIGN KEY (`tb_contract_id`, `tb_institution_id`)
    REFERENCES `tb_contract` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Fato da rotina mensal (migration 051 — D-A29 do cancelamento de nota): contrato
-- × produto × COMPETÊNCIA (YYYY-MM) → item da OS. Idempotência da rotina pela
-- competência gravada no ato (não por created_at — reexecução retroativa injetava
-- em dobro). OS cancelada devolve a competência (deleted='S'); a rotina revive.
CREATE TABLE IF NOT EXISTS `tb_contract_item_competence` (
  `tb_institution_id` INT NOT NULL,
  `tb_contract_id`    INT NOT NULL,
  `tb_product_id`     INT NOT NULL,
  `competence`        CHAR(7) NOT NULL COMMENT 'YYYY-MM',
  `tb_order_id`       INT NOT NULL,
  `terminal`          INT NOT NULL DEFAULT 0,
  `tb_order_item_id`  INT NOT NULL,
  -- D23 (migration 054): condições de cobrança que o contrato tinha NO ATO da
  -- injeção — o lote lê daqui; o contrato editado só governa meses futuros.
  `payment_day`       INT DEFAULT NULL COMMENT 'Dia de vencimento que o contrato tinha NO ATO da injeção (D23)',
  `tb_payment_types_id` INT DEFAULT NULL COMMENT 'Forma combinada NO ATO da injeção (D23); NULL = informar no faturamento',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_contract_id`, `tb_product_id`, `competence`),
  KEY `idx_contract_competence_order` (`tb_institution_id`, `tb_order_id`, `terminal`),
  CONSTRAINT `fk_contract_item_competence_item`
    FOREIGN KEY (`tb_contract_id`, `tb_institution_id`, `tb_product_id`)
    REFERENCES `tb_contract_item` (`tb_contract_id`, `tb_institution_id`, `tb_product_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Ramo de SERVIÇO do backbone tb_order — NATUREZA por PRESENÇA (venda com
-- item de serviço, pedido sincronizado, ordem de serviço): tomador do
-- serviço. `number` = nº de ORIGEM (só o sync grava; web = NULL, como nos
-- ramos irmãos). O CICLO da Ordem de Serviço (trava D5, nº da OS) vive em
-- `tb_service_order` (migration 047 — parecer setes-conceito 2026-09-09).
-- `open_lock` aqui é LEGADO: o setes-sync ainda a grava (NULL) — a coluna
-- morre quando o sync parar (Q-C4); a UNIQUE da trava já saiu.
CREATE TABLE IF NOT EXISTS `tb_order_service` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `terminal`          INT NOT NULL DEFAULT 0,
  `number`            INT DEFAULT NULL,
  `tb_customer_id`    INT NOT NULL,
  `open_lock`         VARCHAR(30) DEFAULT NULL,
  `created_at`        DATETIME NOT NULL,
  `updated_at`        DATETIME NOT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`, `terminal`),
  KEY `idx_service_customer` (`tb_institution_id`, `tb_customer_id`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_tb_order_service_order`
    FOREIGN KEY (`id`, `tb_institution_id`, `terminal`)
    REFERENCES `tb_order` (`id`, `tb_institution_id`, `terminal`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_order_service_customer`
    FOREIGN KEY (`tb_customer_id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- CICLO da Ordem de Serviço do Software House — peça de PROCESSO por ATO
-- (abrir → itens/rotina mensal → faturar → cancelar a nota reabre), único
-- produtor = módulo service-orders (o sync NUNCA grava aqui). Herança em
-- dois níveis Order → OrderService → ServiceOrder (FK). DP7: status A/F na
-- tb_order; `open_lock` mantida pela APLICAÇÃO na mesma transação (abrir =
-- CONCAT(inst,'-',cliente); faturar/cancelar = NULL; cancelar a nota
-- devolve) — a UNIQUE é a rede da D5 (1 OS aberta por cliente).
-- migration 047 (2026-09-09).
CREATE TABLE IF NOT EXISTS `tb_service_order` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `terminal`          INT NOT NULL DEFAULT 0,
  `number`            INT NOT NULL COMMENT 'nº da OS (MAX+1 por institution)',
  `open_lock`         VARCHAR(30) DEFAULT NULL COMMENT 'trava D5 "<inst>-<cliente>"; NULL = faturada/cancelada',
  `created_at`        DATETIME NOT NULL,
  `updated_at`        DATETIME NOT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`, `terminal`),
  UNIQUE KEY `uk_service_order_open`   (`open_lock`),
  UNIQUE KEY `uk_service_order_number` (`tb_institution_id`, `number`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_tb_service_order_service`
    FOREIGN KEY (`id`, `tb_institution_id`, `terminal`)
    REFERENCES `tb_order_service` (`id`, `tb_institution_id`, `terminal`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Ramo FINANCEIRO do backbone (DP10 — "sempre haverá uma ordem"): entidade
-- credora/devedora das ordens nascidas do financeiro (colaborador nos PA,
-- fornecedor nos PM) + trilha da baixa de origem (PA).
CREATE TABLE IF NOT EXISTS `tb_order_financial` (
  `id`                 INT NOT NULL,
  `tb_institution_id`  INT NOT NULL,
  `terminal`           INT NOT NULL DEFAULT 0,
  `tb_entity_id`       INT NOT NULL,
  `tb_order_id_origin` INT NOT NULL DEFAULT 0,
  `origin_parcel`      INT NOT NULL DEFAULT 0,
  `origin_event`       INT NOT NULL DEFAULT 0,
  `created_at`         DATETIME NOT NULL,
  `updated_at`         DATETIME NOT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`, `terminal`),
  KEY `idx_order_financial_entity` (`tb_institution_id`, `tb_entity_id`),
  KEY `idx_order_financial_origin` (`tb_institution_id`, `tb_order_id_origin`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_tb_order_financial_order`
    FOREIGN KEY (`id`, `tb_institution_id`, `terminal`)
    REFERENCES `tb_order` (`id`, `tb_institution_id`, `terminal`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_order_financial_entity`
    FOREIGN KEY (`tb_entity_id`)
    REFERENCES `setes_central`.`tb_entity` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Especialização de MERCADORIA do item universal (DP6): estoque e lista de
-- preço saem do tb_order_item (que fica enxuto p/ qualquer natureza).
CREATE TABLE IF NOT EXISTS `tb_order_item_merchandise` (
  `id`                INT NOT NULL,
  `tb_institution_id` INT NOT NULL,
  `tb_order_id`       INT NOT NULL,
  `terminal`          INT NOT NULL DEFAULT 0,
  `tb_stock_list_id`  INT NOT NULL,
  `tb_price_list_id`  INT DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`, `tb_order_id`, `terminal`),
  KEY `tb_stock_list_id` (`tb_stock_list_id`),
  KEY `updated_at` (`updated_at`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- PARCERIA v2 (Valdo, 2026-07-19 — prompt_parceria_v2.md, migration 016):
-- conceito de ANGARIAÇÃO — colaborador trouxe o cliente; a parceria É do
-- cliente (1 linha por colaborador envolvido; Σ rate ≤ 90 na aplicação;
-- os 10% da Setes são fixos). Sem entidade nomeada (D2); acesso pela ABA
-- Parceria do cliente (D3), gateada como recurso vendável kind 'R' (D4).
-- active (D7) suspende o parceiro sem excluir. A baixa de recebimento lê
-- esta tabela para gerar as ordens PA (rotina de parcerias do settlements).
CREATE TABLE IF NOT EXISTS `tb_partnership` (
  `tb_institution_id`  INT NOT NULL,
  `tb_customer_id`     INT NOT NULL,
  `tb_collaborator_id` INT NOT NULL,
  `rate`               DECIMAL(10,2) NOT NULL DEFAULT 0,
  `active`             CHAR(1) NOT NULL DEFAULT 'S',
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_customer_id`, `tb_collaborator_id`),
  KEY `idx_partnership_collaborator` (`tb_institution_id`, `tb_collaborator_id`),
  KEY `updated_at` (`updated_at`),
  CONSTRAINT `fk_tb_partnership_customer`
    FOREIGN KEY (`tb_customer_id`, `tb_institution_id`)
    REFERENCES `tb_customer` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_tb_partnership_collaborator`
    FOREIGN KEY (`tb_collaborator_id`, `tb_institution_id`)
    REFERENCES `tb_collaborator` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ============================================================================
-- Fase Faturamento Fiscal e Financeiro (2026-08-16) — blocos canônicos.
-- Fonte: Infra-IA/prompts/prompt_fase_faturamento_financeiro.md (32 decisões)
-- + parecer setes-conceito. Migration correspondente: setes-api 025/026.
-- Regra de Tributação: SELETOR (só campos do WHERE do motor) + peças 1:1 por
-- tributo — PRESENÇA = a regra DEFINE o tributo (isenção = presença com
-- alíquota nula). Coringas por NULL (produto/cliente/estado/ncm). As 6
-- sutilezas do matching vivem em @shared/tax-rule. tb_tax_ruler (baseline
-- legado) foi APOSENTADA pela decisão 30. FKs cross-schema só em INT (nota de
-- collation na migration 025); CSTs validados na aplicação.
-- Decisão 35 (2026-08-19, migration 029): `direction` OBRIGATÓRIA E/S — toda
-- regra declara o sentido, sem coringa (paridade com NAT_SENTIDO do legado);
-- o sentido da OPERAÇÃO vem do way da natureza (tb_cfop, sempre E/S).
-- ============================================================================

-- Regra de tributação de SERVIÇO (ISS) — prompt_regra_tributacao_servico.md
-- (D1/D4/D12/D13, 2026-09-02): o que o MUNICÍPIO cobra de um item da Lista
-- de Serviços (LC 116): cidade de incidência × item → alíquota + código
-- municipal. Dado fiscal INTERPRETÁVEL do cliente (schema do cliente, como
-- MVA/FCP — nunca compartilhado na central, D8). tb_service_list_id SEM FK
-- física (catálogo central varchar — validado na peça, padrão dos CSTs da
-- 025); tb_city_id com FK à central. tb_taxes_id = elo da reforma (IBS),
-- sem FK até o IBS.E10.P4 (a da tb_tax_rule nasceu com a 090). Unicidade do FATO (institution ×
-- cidade × item) garantida pela aplicação (409) — soft delete impede UNIQUE.
CREATE TABLE IF NOT EXISTS `tb_service_tax_rule` (
  `id`                  int(11) NOT NULL,
  `tb_institution_id`   int(11) NOT NULL,
  `tb_city_id`          int(11) NOT NULL,
  `tb_service_list_id`  varchar(10) NOT NULL,
  `aliq`                decimal(10,2) NOT NULL DEFAULT 0.00,
  `municipal_code`      varchar(20) DEFAULT NULL,
  `national_code`       char(6) DEFAULT NULL COMMENT 'cTribNac (setes_central.tb_service_national_code); NULL = único desdobro do subitem, derivado (migration 058, D-N11a)',
  `active`              char(1) NOT NULL DEFAULT 'S',
  `tb_taxes_id`         int(11) DEFAULT NULL,
  `created_at`          datetime DEFAULT NULL,
  `updated_at`          datetime DEFAULT NULL,
  `deleted`             char(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_service_tax_rule_fact` (`tb_institution_id`, `tb_city_id`, `tb_service_list_id`),
  CONSTRAINT `fk_service_tax_rule_institution` FOREIGN KEY (`tb_institution_id`) REFERENCES `setes_central`.`tb_institution` (`id`),
  CONSTRAINT `fk_service_tax_rule_city` FOREIGN KEY (`tb_city_id`) REFERENCES `setes_central`.`tb_city` (`id`),
  CONSTRAINT `fk_service_tax_rule_national_code` FOREIGN KEY (`national_code`) REFERENCES `setes_central`.`tb_service_national_code` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- TIPO do produto (`tb_product.kind`, migration 087 do setes-api — PROD.E11.P1; ERP-DESKTOP-SINCRONIZADOR#8 e D-PR80, 2026-11-29):
-- domínio FECHADO P (acabado) · M (matéria-prima) · C (consumo) · S (serviço). Mercadoria = P, M e C (peça `@shared/product-kind`);
-- serviço = S. O `CREATE TABLE` do `tb_product` é do baseline do setes-api (001; a coluna `kind` vem da 019), fora deste canônico.
-- CHECK BINÁRIO (a tabela é utf8mb4_general_ci: sem o COLLATE um 'c' minúsculo passaria); o boot do setes-api confere o NOME em cada
-- schema vivo (`assertProductKindChecks`).
ALTER TABLE `tb_product`
  ADD CONSTRAINT IF NOT EXISTS `ck_product_kind`
    CHECK (`kind` COLLATE utf8mb4_bin IN ('P', 'M', 'C', 'S'));

-- Especialização FISCAL do serviço (D3 — espelho da tb_merchandise, herança
-- por PK compartilhada com tb_product kind='S'): o serviço aponta a REGRA
-- (D1, FK literal). Natureza do produto continua sendo tb_product.kind.
CREATE TABLE IF NOT EXISTS `tb_service` (
  `id`                      int(11) NOT NULL,
  `tb_institution_id`       int(11) NOT NULL,
  `tb_service_tax_rule_id`  int(11) DEFAULT NULL,
  `nbs`                     char(9) DEFAULT NULL COMMENT 'NBS do serviço (setes_central.tb_nbs.code) — cNBS do DPS (D-IB6, migration 066)',
  `created_at`              datetime DEFAULT NULL,
  `updated_at`              datetime DEFAULT NULL,
  `deleted`                 char(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_service_tax_rule` (`tb_service_tax_rule_id`, `tb_institution_id`),
  CONSTRAINT `fk_service_product` FOREIGN KEY (`id`, `tb_institution_id`) REFERENCES `tb_product` (`id`, `tb_institution_id`),
  CONSTRAINT `fk_service_tax_rule` FOREIGN KEY (`tb_service_tax_rule_id`, `tb_institution_id`) REFERENCES `tb_service_tax_rule` (`id`, `tb_institution_id`),
  CONSTRAINT `fk_service_nbs` FOREIGN KEY (`nbs`) REFERENCES `setes_central`.`tb_nbs` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Classificação IBS/CBS que o SERVIÇO presume (fase IBS/CBS — D-IB6/D-IB22, migration 066):
-- peça 1:1 de tb_service; presença = "o serviço está classificado". FK física ao CÓDIGO do
-- cClassTrib (a vigência e a aplicabilidade na NFS-e são conferidas pela peça
-- @shared/ibscbs-classification na data do fato). CST nunca é guardado (= prefixo).
CREATE TABLE IF NOT EXISTS `tb_service_ibscbs` (
  `id`                    int(11) NOT NULL COMMENT 'tb_service.id',
  `tb_institution_id`     int(11) NOT NULL,
  `classification_code`   char(6) NOT NULL COMMENT 'cClassTrib escolhido (CST derivado = prefixo)',
  `place_indicator_code`  char(6) NOT NULL COMMENT 'cIndOp escolhido (o Anexo VIII só sugere)',
  `tb_user_id`            int(11) DEFAULT NULL,
  `created_at`            datetime DEFAULT NULL,
  `updated_at`            datetime DEFAULT NULL,
  `deleted`               char(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_service_ibscbs_classification` (`classification_code`),
  KEY `idx_service_ibscbs_place` (`place_indicator_code`),
  CONSTRAINT `fk_service_ibscbs_service` FOREIGN KEY (`id`, `tb_institution_id`) REFERENCES `tb_service` (`id`, `tb_institution_id`),
  CONSTRAINT `fk_service_ibscbs_classification` FOREIGN KEY (`classification_code`) REFERENCES `setes_central`.`tb_tax_ibscbs_classification` (`code`),
  CONSTRAINT `fk_service_ibscbs_place` FOREIGN KEY (`place_indicator_code`) REFERENCES `setes_central`.`tb_ibscbs_place_indicator` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- UNIDADE DE VENDA da mercadoria (cadastro de produtos, onda 1 — migration 071 do setes-api;
-- Infra-IA/prompts/prompt_modulo_products.md §12/§16.2, D-PR15/D-PR16/D-PR19/D-PR31): NÍVEL da
-- mercadoria = unidade × FATOR em unidades-base × GTIN; nível 1 = base (fator 1). tb_merchandise
-- vive só no baseline (dump do legado) — aqui entram a tabela nova e as 2 designações aditivas.
-- Escopo (PADROES_BANCO §12): tabela do GRUPO.
CREATE TABLE IF NOT EXISTS `tb_merchandise_trade_unit` (
  `tb_institution_id` INT NOT NULL,
  `tb_merchandise_id` INT NOT NULL,
  `level`             INT NOT NULL COMMENT '1 = unidade-base (fator 1); demais = níveis comerciais (caixa, fardo...)',
  `tb_measure_id`     INT NOT NULL COMMENT 'Unidade (setes_central.tb_measure) — a abreviação vai no uCom/uTrib',
  `tb_package_id`     INT DEFAULT NULL COMMENT 'Embalagem descritiva (D-PR18) — NULL = sem; nunca a sentinela',
  `factor`            DECIMAL(14,6) NOT NULL COMMENT 'Quantas unidades-base o nível contém (> 0)',
  `gtin`              VARCHAR(14) DEFAULT NULL COMMENT 'GTIN GS1 do nível (cEAN); NULL = sem GTIN (o literal SEM GTIN nunca é gravado)',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  `live_gtin`         VARCHAR(14) AS (IF(`deleted` = 'N', LPAD(`gtin`, 14, '0'), NULL)) PERSISTENT
                      COMMENT 'GTIN das linhas vivas na forma de 14 dígitos da GS1 — sustenta o UNIQUE do catálogo (D-PR19, A-PR3)',
  `live_marker`       TINYINT AS (IF(`deleted` = 'N', 1, NULL)) PERSISTENT
                      COMMENT '1 nas linhas vivas, NULL nas excluídas — sustenta o UNIQUE (unidade, fator) (D-PR31)',
  PRIMARY KEY (`tb_institution_id`, `tb_merchandise_id`, `level`),
  UNIQUE KEY `uq_mtu_live_gtin` (`tb_institution_id`, `live_gtin`),
  UNIQUE KEY `uq_mtu_live_unit_factor` (`tb_institution_id`, `tb_merchandise_id`, `tb_measure_id`, `factor`, `live_marker`),
  KEY `idx_mtu_merchandise` (`tb_merchandise_id`, `tb_institution_id`),
  KEY `idx_mtu_measure` (`tb_measure_id`),
  KEY `idx_mtu_package` (`tb_package_id`),
  CONSTRAINT `fk_mtu_merchandise` FOREIGN KEY (`tb_merchandise_id`, `tb_institution_id`)
    REFERENCES `tb_merchandise` (`id`, `tb_institution_id`) ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_mtu_measure` FOREIGN KEY (`tb_measure_id`)
    REFERENCES `setes_central`.`tb_measure` (`id`) ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `fk_mtu_package` FOREIGN KEY (`tb_package_id`)
    REFERENCES `setes_central`.`tb_package` (`id`) ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `ck_mtu_level` CHECK (`level` >= 1),
  CONSTRAINT `ck_mtu_factor` CHECK (`factor` > 0),
  CONSTRAINT `ck_mtu_base_factor` CHECK (`level` <> 1 OR `factor` = 1),
  CONSTRAINT `ck_mtu_gtin_form` CHECK (`gtin` IS NULL OR `gtin` REGEXP '^([0-9]{8}|[0-9]{12}|[0-9]{13}|[0-9]{14})$'),
  CONSTRAINT `ck_mtu_deleted` CHECK (`deleted` IN ('N', 'S'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Unidade de venda da mercadoria: nível × unidade × fator × GTIN (D-PR15)';

-- Designações da mercadoria (D-PR16): aditivas, NULL = o padrão (tributável = a própria unidade vendida;
-- vendido por omissão = a base). FK composta para o nível do MESMO produto — a designação só aponta nível
-- que existe; NULL não é conferido (MATCH SIMPLE).
ALTER TABLE `tb_merchandise`
  ADD COLUMN IF NOT EXISTS `taxable_trade_level` INT DEFAULT NULL
    COMMENT 'Nível tributável (uTrib/cEANTrib — D-PR16); NULL = a própria unidade vendida',
  ADD COLUMN IF NOT EXISTS `default_sale_trade_level` INT DEFAULT NULL
    COMMENT 'Nível vendido quando o item não diz (D-PR16); NULL = a unidade-base';

ALTER TABLE `tb_merchandise`
  ADD CONSTRAINT `fk_merchandise_taxable_level` FOREIGN KEY IF NOT EXISTS
    (`tb_institution_id`, `id`, `taxable_trade_level`)
    REFERENCES `tb_merchandise_trade_unit` (`tb_institution_id`, `tb_merchandise_id`, `level`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  ADD CONSTRAINT `fk_merchandise_sale_level` FOREIGN KEY IF NOT EXISTS
    (`tb_institution_id`, `id`, `default_sale_trade_level`)
    REFERENCES `tb_merchandise_trade_unit` (`tb_institution_id`, `tb_merchandise_id`, `level`)
    ON DELETE NO ACTION ON UPDATE NO ACTION;

-- FABRICANTE da mercadoria (cadastro de produtos — PROD.E9.P1, migration 080 do setes-api; D-PR60, D-PR62, D-PR64, D-PR65):
-- CNPJ do fabricante (CNPJFab, I05e da NF-e) — especialização 1:1 da mercadoria; só existe linha quando a mercadoria NÃO é
-- produzida em escala relevante (indEscala = N). CNPJ canônico [0-9A-Z]{12}[0-9]{2}, sem máscara (CNPJ alfanumérico).
CREATE TABLE IF NOT EXISTS `tb_merchandise_factory` (
  `tb_institution_id` int(11) NOT NULL,
  `tb_merchandise_id` int(11) NOT NULL,
  `cnpj`              char(14) NOT NULL COMMENT 'CNPJ do fabricante (CNPJFab, I05e) — canônico [0-9A-Z]{12}[0-9]{2}, sem máscara (D-PR64)',
  `created_at`        datetime DEFAULT NULL,
  `updated_at`        datetime DEFAULT NULL,
  `deleted`           char(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_merchandise_id`),
  KEY `idx_mf_merchandise` (`tb_merchandise_id`, `tb_institution_id`),
  CONSTRAINT `fk_mf_merchandise` FOREIGN KEY (`tb_merchandise_id`, `tb_institution_id`)
    REFERENCES `tb_merchandise` (`id`, `tb_institution_id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  CONSTRAINT `ck_mf_cnpj_form` CHECK (`cnpj` COLLATE utf8mb4_bin REGEXP '^[0-9A-Z]{12}[0-9]{2}$'),
  CONSTRAINT `ck_mf_deleted` CHECK (`deleted` COLLATE utf8mb4_bin IN ('N', 'S'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Fabricante da mercadoria: CNPJ do fabricante (CNPJFab) — especialização 1:1 (PROD.E9.P1, D-PR65)';

-- Regra de tributação de SERVIÇO POR ITEM da ordem — irmã da
-- tb_order_item_tax_rule (D14 do prompt_regra_tributacao_servico.md:
-- paridade com mercadoria, INCLUINDO RegraDireta). origin 'A' = gravada
-- pelo /billing/validate (re-resolvida a cada validação); 'M' = escolha
-- manual do cliente (nunca sobrescrita). FK da regra não é física (mesma
-- escolha da 031: regra soft-deletada é detectada no faturamento).
CREATE TABLE IF NOT EXISTS `tb_order_item_service_tax_rule` (
  `tb_order_id`             int(11) NOT NULL,
  `tb_order_item_id`        int(11) NOT NULL,
  `tb_institution_id`       int(11) NOT NULL,
  `terminal`                int(11) NOT NULL DEFAULT 0,
  `kind`                    varchar(50) NOT NULL DEFAULT 'Service',
  `tb_service_tax_rule_id`  int(11) NOT NULL,
  `origin`                  char(1) NOT NULL,
  `created_at`              datetime DEFAULT NULL,
  `updated_at`              datetime DEFAULT NULL,
  `deleted`                 char(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_order_id`,`tb_order_item_id`,`tb_institution_id`,`terminal`,`kind`),
  KEY `idx_oistr_rule` (`tb_institution_id`,`tb_service_tax_rule_id`),
  CONSTRAINT `fk_oistr_order` FOREIGN KEY (`tb_order_id`,`tb_institution_id`,`terminal`)
    REFERENCES `tb_order` (`id`,`tb_institution_id`,`terminal`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- REGISTRO DA REFORMA TRIBUTÁRIA do estabelecimento (espelho da migration 090 do setes-api — setes-api:IBS.E10.P2; decisões 2.1,
-- 2.3, 2.4 e 2.5 da frente "item sem classificação de IBS/CBS"). Registro à parte que uma ou muitas regras apontam, como no ERP
-- Desktop: a classificação (cClassTrib) e o diferimento por tributo (U = IBS da UF, M = IBS do município, C = CBS; linha ausente =
-- sem diferimento). Nasce ANTES da `tb_tax_rule`, que o aponta pela FK composta `fk_tax_rule_taxes_ibscbs`.
CREATE TABLE IF NOT EXISTS `tb_taxes_ibscbs` (
  `id`                   INT(11) NOT NULL,
  `tb_institution_id`    INT(11) NOT NULL,
  `description`          VARCHAR(100) NOT NULL,
  `classification_code`  CHAR(6) NOT NULL COMMENT 'cClassTrib (CST derivado = prefixo)',
  `created_at`           DATETIME DEFAULT NULL,
  `updated_at`           DATETIME DEFAULT NULL,
  `deleted`              CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`),
  KEY `idx_taxes_ibscbs_institution` (`tb_institution_id`, `id`),
  KEY `idx_taxes_ibscbs_classification` (`classification_code`),
  CONSTRAINT `fk_taxes_ibscbs_classification` FOREIGN KEY (`classification_code`)
    REFERENCES `setes_central`.`tb_tax_ibscbs_classification` (`code`),
  CONSTRAINT `ck_taxes_ibscbs_code` CHECK (`classification_code` REGEXP '^[0-9]{6}$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Registro da reforma tributaria (IBS/CBS) do estabelecimento, que as regras de tributacao apontam (nao e o catalogo de CST setes_central.tb_tax_ibscbs)';

CREATE TABLE IF NOT EXISTS `tb_taxes_ibscbs_deferral` (
  `id`                 INT(11) NOT NULL COMMENT 'tb_taxes_ibscbs.id',
  `tb_institution_id`  INT(11) NOT NULL,
  `tax`                CHAR(1) NOT NULL COMMENT 'U = IBS da UF, M = IBS do municipio, C = CBS',
  `rate`               DECIMAL(7,4) NOT NULL COMMENT 'pDif: percentual de diferimento (acima de 0 e ate 100)',
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`, `tb_institution_id`, `tax`),
  CONSTRAINT `fk_taxes_ibscbs_deferral_parent` FOREIGN KEY (`id`, `tb_institution_id`)
    REFERENCES `tb_taxes_ibscbs` (`id`, `tb_institution_id`),
  CONSTRAINT `ck_taxes_ibscbs_deferral_tax` CHECK (`tax` COLLATE utf8mb4_bin IN ('U', 'M', 'C')),
  CONSTRAINT `ck_taxes_ibscbs_deferral_rate` CHECK (`rate` > 0 AND `rate` <= 100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Diferimento do registro da reforma tributaria do estabelecimento, por tributo (linha ausente = sem diferimento)';

-- GRUPO.E7.P2 (PM-30, espelho da migration 086 do setes-api): a regra de tributação e as 6 peças têm a institution na
-- CHAVE — PK (`id`, `tb_institution_id`) e FK composta das peças para a regra; matriz e filial no mesmo schema com o mesmo
-- `id` (TRB_CODIGO de cada Firebird) não se sobrescrevem.
-- IBS.E10.P2 (espelho da migration 090): a coluna `tb_taxes_id` (sem tabela) virou o elo `tb_taxes_ibscbs_id` com FK composta ao
-- registro da reforma do mesmo estabelecimento.
CREATE TABLE IF NOT EXISTS `tb_tax_rule` (
  `id`                 INT(11) NOT NULL,
  `tb_institution_id`  INT(11) NOT NULL,
  `tb_product_id`      INT(11) DEFAULT NULL,
  `tb_entity_id`       INT(11) DEFAULT NULL,
  `ncm`                VARCHAR(8) DEFAULT NULL,
  `origin`             CHAR(1) NOT NULL,
  `final_consumer`     CHAR(1) NOT NULL DEFAULT 'N',
  `simples`            CHAR(1) NOT NULL DEFAULT 'N',
  `st`                 CHAR(1) NOT NULL DEFAULT 'N',
  `purpose`            CHAR(1) NOT NULL DEFAULT '0',
  `direction`          CHAR(1) NOT NULL DEFAULT 'S',
  `tb_cfop_id`         VARCHAR(10) DEFAULT NULL,
  `tb_state_id`        INT(11) DEFAULT NULL,
  `tb_observation_id`  INT(11) DEFAULT NULL,
  `tb_taxes_ibscbs_id` INT(11) DEFAULT NULL
    COMMENT 'tb_taxes_ibscbs.id: registro da reforma do mesmo estabelecimento (NULL = sem registro)',
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`),
  KEY `idx_tax_rule_selector` (`tb_institution_id`,`origin`,`st`,`final_consumer`,`simples`,`purpose`),
  KEY `idx_tax_rule_ncm` (`ncm`),
  KEY `idx_tax_rule_cfop` (`tb_cfop_id`),
  KEY `idx_tax_rule_taxes_ibscbs` (`tb_taxes_ibscbs_id`,`tb_institution_id`),
  CONSTRAINT `fk_tax_rule_entity` FOREIGN KEY (`tb_entity_id`) REFERENCES `setes_central`.`tb_entity` (`id`),
  CONSTRAINT `fk_tax_rule_state` FOREIGN KEY (`tb_state_id`) REFERENCES `setes_central`.`tb_state` (`id`),
  CONSTRAINT `fk_tax_rule_taxes_ibscbs` FOREIGN KEY (`tb_taxes_ibscbs_id`,`tb_institution_id`)
    REFERENCES `tb_taxes_ibscbs` (`id`,`tb_institution_id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_tax_rule_icms` (
  `id`                          INT(11) NOT NULL,
  `tb_institution_id`           INT(11) NOT NULL,
  `tb_tax_icms_nr_id`           CHAR(2) DEFAULT NULL,
  `tb_tax_icms_sn_id`           CHAR(3) DEFAULT NULL,
  `tb_deter_base_tax_icms_id`   CHAR(2) DEFAULT NULL,
  `tb_discharge_icms_id`        INT(11) DEFAULT NULL,
  `aliq`                        DECIMAL(10,2) DEFAULT NULL,
  `aliq_reduction`              DECIMAL(10,2) DEFAULT NULL,
  `base_reduction`              DECIMAL(10,2) DEFAULT NULL,
  `deferred`                    CHAR(1) NOT NULL DEFAULT 'N',
  `deferred_aliq`               DECIMAL(10,2) DEFAULT NULL,
  `highlight`                   CHAR(1) NOT NULL DEFAULT 'N',
  `created_at`                  DATETIME DEFAULT NULL,
  `updated_at`                  DATETIME DEFAULT NULL,
  `deleted`                     CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`),
  CONSTRAINT `fk_txr_icms_rule` FOREIGN KEY (`id`,`tb_institution_id`) REFERENCES `tb_tax_rule` (`id`,`tb_institution_id`),
  CONSTRAINT `fk_txr_icms_discharge` FOREIGN KEY (`tb_discharge_icms_id`) REFERENCES `setes_central`.`tb_discharge_icms` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_tax_rule_icms_st` (
  `id`                             INT(11) NOT NULL,
  `tb_institution_id`              INT(11) NOT NULL,
  `tb_deter_base_tax_icms_st_id`   CHAR(2) DEFAULT NULL,
  `propagate_base_reduction`       CHAR(1) NOT NULL DEFAULT 'N',
  `created_at`                     DATETIME DEFAULT NULL,
  `updated_at`                     DATETIME DEFAULT NULL,
  `deleted`                        CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`),
  CONSTRAINT `fk_txr_st_rule` FOREIGN KEY (`id`,`tb_institution_id`) REFERENCES `tb_tax_rule` (`id`,`tb_institution_id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_tax_rule_ipi` (
  `id`              INT(11) NOT NULL,
  `tb_institution_id`  INT(11) NOT NULL,
  `tb_tax_ipi_id`   CHAR(2) NOT NULL,
  `aliq`            DECIMAL(10,2) DEFAULT NULL,
  `created_at`      DATETIME DEFAULT NULL,
  `updated_at`      DATETIME DEFAULT NULL,
  `deleted`         CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`),
  CONSTRAINT `fk_txr_ipi_rule` FOREIGN KEY (`id`,`tb_institution_id`) REFERENCES `tb_tax_rule` (`id`,`tb_institution_id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_tax_rule_pis_cofins` (
  `id`          INT(11) NOT NULL,
  `tb_institution_id`  INT(11) NOT NULL,
  `kind`        CHAR(1) NOT NULL,
  `cst`         CHAR(2) NOT NULL,
  `aliq`        DECIMAL(10,2) DEFAULT NULL,
  `created_at`  DATETIME DEFAULT NULL,
  `updated_at`  DATETIME DEFAULT NULL,
  `deleted`     CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`,`kind`),
  CONSTRAINT `fk_txr_piscofins_rule` FOREIGN KEY (`id`,`tb_institution_id`) REFERENCES `tb_tax_rule` (`id`,`tb_institution_id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_tax_rule_ii` (
  `id`             INT(11) NOT NULL,
  `tb_institution_id`  INT(11) NOT NULL,
  `ii_aliq`        DECIMAL(10,2) DEFAULT NULL,
  `irpj_aliq`      DECIMAL(10,2) DEFAULT NULL,
  `csll_aliq`      DECIMAL(10,2) DEFAULT NULL,
  `afrmm_aliq`     DECIMAL(10,5) DEFAULT NULL,
  `siscomex_aliq`  DECIMAL(10,5) DEFAULT NULL,
  `created_at`     DATETIME DEFAULT NULL,
  `updated_at`     DATETIME DEFAULT NULL,
  `deleted`        CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`),
  CONSTRAINT `fk_txr_ii_rule` FOREIGN KEY (`id`,`tb_institution_id`) REFERENCES `tb_tax_rule` (`id`,`tb_institution_id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Parcelamento ELABORADO da ordem (decisões 25/31): presença = negociação
-- parcela a parcela; ausência = o prazo string do tb_order_billing gera as
-- parcelas no faturamento. O financeiro só consome o materializado.
CREATE TABLE IF NOT EXISTS `tb_order_installment` (
  `tb_institution_id`    INT(11) NOT NULL,
  `tb_order_id`          INT(11) NOT NULL,
  `terminal`             INT(11) NOT NULL DEFAULT 0,
  `parcel`               SMALLINT NOT NULL,
  `due_date`             DATE NOT NULL,
  `amount`               DECIMAL(15,2) NOT NULL,
  `tb_payment_types_id`  INT(11) DEFAULT NULL,
  `created_at`           DATETIME DEFAULT NULL,
  `updated_at`           DATETIME DEFAULT NULL,
  `deleted`              CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`,`tb_order_id`,`terminal`,`parcel`),
  CONSTRAINT `fk_order_installment_order` FOREIGN KEY (`tb_order_id`,`tb_institution_id`,`terminal`) REFERENCES `tb_order` (`id`,`tb_institution_id`,`terminal`),
  CONSTRAINT `fk_order_installment_paytype` FOREIGN KEY (`tb_payment_types_id`) REFERENCES `setes_central`.`tb_payment_types` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ============================================================================
-- W2 Onda 2 (2026-08-20) — Catálogo MVA/FCP por UF×NCM.
-- Fonte: Infra-IA/prompts/prompt_fase_faturamento_financeiro.md (Rodada 3 +
-- desenho do Valdo) + tributacao.md P2.7/P3.1/P7.1. Dado FISCAL INTERPRETÁVEL
-- (decisão Q22): schema do CLIENTE, sem compartilhamento entre institutions —
-- cada contador tem sua leitura do MVA; divergência não é mediável pela Setes.
-- Chave UF × NCM × institution (P2.7): a mesma tabela serve ICMS-ST (alíquota/
-- MVA pela UF do DESTINATÁRIO) e ICMS próprio no Simples (alíquota NR pela UF
-- do EMITENTE) — quem escolhe o stateId é o caller do motor, não a tabela.
-- ============================================================================

CREATE TABLE IF NOT EXISTS `tb_state_mva_ncm` (
  `id`                 INT(11) NOT NULL,
  `tb_institution_id`  INT(11) NOT NULL,
  `tb_state_id`        INT(11) NOT NULL,
  `ncm`                VARCHAR(8) NOT NULL,
  `internal_aliq`      DECIMAL(10,2) NOT NULL DEFAULT 0,
  `mva_original`       DECIMAL(10,4) NOT NULL DEFAULT 0,
  `mva_adjusted`       DECIMAL(10,4) DEFAULT NULL,
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_state_mva_ncm` (`tb_institution_id`,`tb_state_id`,`ncm`),
  CONSTRAINT `fk_state_mva_ncm_state` FOREIGN KEY (`tb_state_id`) REFERENCES `setes_central`.`tb_state` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Match do NCM: IGUALDADE EXATA (mesma fidelidade da decisão 36 do motor da
-- regra) — sem prefixo aqui, diferente do FCP abaixo.

CREATE TABLE IF NOT EXISTS `tb_state_fcp_ncm` (
  `id`                 INT(11) NOT NULL,
  `tb_institution_id`  INT(11) NOT NULL,
  `tb_state_id`        INT(11) NOT NULL,
  `ncm`                VARCHAR(8) NOT NULL,
  `aliq`               DECIMAL(10,2) NOT NULL DEFAULT 0,
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_state_fcp_ncm` (`tb_institution_id`,`tb_state_id`,`ncm`),
  CONSTRAINT `fk_state_fcp_ncm_state` FOREIGN KEY (`tb_state_id`) REFERENCES `setes_central`.`tb_state` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Match do NCM: PREFIXO (P7.1 — "o NCM da tabela pode ser parcial; a
-- primeira linha que casar vence"; resolver escolhe o prefixo MAIS
-- específico, não a ordem de inserção).

-- ============================================================================
-- W2 Onda 3 (2026-08-20) — Regra de tributação POR ITEM da ordem.
-- Port da TB_ITENS_NFL_TRIBUTACAO (P2.6b — modo RegraDireta) com papel
-- ampliado (rodada R4): a VALIDAÇÃO do faturamento grava a regra achada
-- (origin 'A'); a escolha manual do cliente é origin 'M' e nunca é
-- sobrescrita. O faturamento consome a regra gravada sem rebuscar (mata a
-- dupla checagem do legado). PK inclui kind (correção sobre o legado).
-- Migration correspondente: setes-api 031.
-- ============================================================================

CREATE TABLE IF NOT EXISTS `tb_order_item_tax_rule` (
  `tb_order_id`        INT(11) NOT NULL,
  `tb_order_item_id`   INT(11) NOT NULL,
  `tb_institution_id`  INT(11) NOT NULL,
  `terminal`           INT(11) NOT NULL DEFAULT 0,
  `kind`               VARCHAR(50) NOT NULL DEFAULT 'Sale',
  `tb_tax_rule_id`     INT(11) NOT NULL,
  `tb_cfop_id`         VARCHAR(10) DEFAULT NULL,
  `set_financial`      CHAR(1) NOT NULL DEFAULT 'S',
  `origin`             CHAR(1) NOT NULL,
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_order_id`,`tb_order_item_id`,`tb_institution_id`,`terminal`,`kind`),
  KEY `idx_oitr_rule` (`tb_institution_id`,`tb_tax_rule_id`),
  CONSTRAINT `fk_oitr_order` FOREIGN KEY (`tb_order_id`,`tb_institution_id`,`terminal`)
    REFERENCES `tb_order` (`id`,`tb_institution_id`,`terminal`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ============================================================================
-- Comissão + Devolução (2026-08-24) — rodada Q1–Q5 do Valdo + parecer
-- setes-conceito. Comissão = lançamento IMUTÁVEL por ITEM faturado
-- (devolução = value NEGATIVO, nunca UPDATE/DELETE); tb_order_item_return =
-- elo item devolvido → item vendido (equiv. TB_ITENS_DEV, saldo devolvível
-- DERIVADO); tb_order_stock_adjust_return = âncora do ajuste no pedido de
-- venda original (vendedor DERIVADO do tb_order_sale — D3). tb_kickback do
-- baseline foi DROPADA (mesmo conceito, nome errado — DROP autorizado).
-- Migration correspondente: setes-api 035.
-- ============================================================================

CREATE TABLE IF NOT EXISTS `tb_commission` (
  `id`                 INT(11) NOT NULL,
  `tb_institution_id`  INT(11) NOT NULL,
  `terminal`           INT(11) NOT NULL DEFAULT 0,
  `kind`               CHAR(1) NOT NULL DEFAULT 'F',
  `tb_order_id`        INT(11) NOT NULL,
  `tb_order_item_id`   INT(11) NOT NULL,
  `tb_order_item_kind` VARCHAR(50) NOT NULL DEFAULT 'Sale',
  `tb_customer_id`     INT(11) NOT NULL,
  `tb_salesman_id`     INT(11) NOT NULL,
  `base_value`         DECIMAL(10,2) NOT NULL,
  `aliq`               DECIMAL(10,2) NOT NULL,
  `value`              DECIMAL(10,2) NOT NULL,
  `dt_payment`         DATE DEFAULT NULL,
  `created_at`         DATETIME DEFAULT NULL,
  `updated_at`         DATETIME DEFAULT NULL,
  `deleted`            CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`,`terminal`),
  KEY `idx_commission_item` (`tb_institution_id`,`tb_order_id`,`tb_order_item_id`),
  KEY `idx_commission_salesman` (`tb_institution_id`,`tb_salesman_id`),
  CONSTRAINT `fk_commission_order` FOREIGN KEY (`tb_order_id`,`tb_institution_id`,`terminal`)
    REFERENCES `tb_order` (`id`,`tb_institution_id`,`terminal`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
-- kind: 'F'aturamento | 'R'ecebimento (modo por config — Q5; só 'F' tem
-- produtor na versão mínima).

CREATE TABLE IF NOT EXISTS `tb_order_item_return` (
  `id`                   INT(11) NOT NULL,
  `tb_institution_id`    INT(11) NOT NULL,
  `tb_order_id`          INT(11) NOT NULL,
  `terminal`             INT(11) NOT NULL DEFAULT 0,
  `kind`                 VARCHAR(50) NOT NULL DEFAULT 'Adjust',
  `tb_order_id_ori`      INT(11) NOT NULL,
  `tb_order_item_id_ori` INT(11) NOT NULL,
  `terminal_ori`         INT(11) NOT NULL DEFAULT 0,
  `kind_ori`             VARCHAR(50) NOT NULL DEFAULT 'Sale',
  `created_at`           DATETIME DEFAULT NULL,
  `updated_at`           DATETIME DEFAULT NULL,
  `deleted`              CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`,`tb_order_id`,`terminal`,`kind`),
  KEY `idx_item_return_ori` (`tb_institution_id`,`tb_order_id_ori`,`tb_order_item_id_ori`),
  CONSTRAINT `fk_item_return_item` FOREIGN KEY
    (`id`,`tb_institution_id`,`tb_order_id`,`terminal`,`kind`)
    REFERENCES `tb_order_item` (`id`,`tb_institution_id`,`tb_order_id`,`terminal`,`kind`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_general_ci;
-- COLLATE general_ci: a FK composta inclui `kind` VARCHAR e precisa casar
-- com a colação do tb_order_item do baseline (divergir = errno 150).

CREATE TABLE IF NOT EXISTS `tb_order_stock_adjust_return` (
  `id`                INT(11) NOT NULL,
  `tb_institution_id` INT(11) NOT NULL,
  `terminal`          INT(11) NOT NULL DEFAULT 0,
  `tb_order_id_ori`   INT(11) NOT NULL,
  `terminal_ori`      INT(11) NOT NULL DEFAULT 0,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`,`terminal`),
  KEY `idx_adjust_return_ori` (`tb_institution_id`,`tb_order_id_ori`),
  CONSTRAINT `fk_adjust_return_adjust` FOREIGN KEY (`id`,`tb_institution_id`,`terminal`)
    REFERENCES `tb_order_stock_adjust` (`id`,`tb_institution_id`,`terminal`)
) ENGINE=InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- =====================================================================
-- VIEWs de POLÍTICA publicadas para as APIs fiscais (espelho da migration 065 do setes-api —
-- D-F32, Infra-IA/prompts/prompt_apis_fiscais_isoladas.md §14). Sem subconsulta na LISTA do
-- SELECT (o MariaDB não funde): o "último evento" vai no ON por NOT EXISTS.
--   vw_order_interface — interface do RAMO por pedido (o setes-api lê dela desde a F2a A2 — resolveOrderInterface; D-A31)
--   Migration 068 (F2a A2, 2026-10-12): interface_key com COLLATE utf8mb4_bin — derivada de literal, sem ele dá erro 1267
--   numa conexão de outra colação (PADROES_BANCO §11 regra 3). Rodar este bloco com SET NAMES utf8mb4 (latin1 → erro 1253).
--   vw_invoice_life    — VIDA vigente da nota (último E) + último evento (E/C) — D-N27
-- =====================================================================
CREATE OR REPLACE VIEW `vw_order_interface` AS
SELECT o.`tb_institution_id`,
       o.`id`       AS `tb_order_id`,
       o.`terminal`,
       (CASE
          WHEN so.`id` IS NOT NULL THEN 'service-orders'
          WHEN ra.`id` IS NOT NULL THEN 'order-returns'
          ELSE 'orders'
        END) COLLATE utf8mb4_bin AS `interface_key`
  FROM `tb_order` o
  LEFT JOIN `tb_service_order` so
    ON so.`id` = o.`id` AND so.`tb_institution_id` = o.`tb_institution_id`
   AND so.`terminal` = o.`terminal` AND so.`deleted` = 'N'
  LEFT JOIN `tb_order_stock_adjust_return` ra
    ON ra.`id` = o.`id` AND ra.`tb_institution_id` = o.`tb_institution_id`
   AND ra.`terminal` = o.`terminal`;

-- ---------------------------------------------------------------------------
-- 2. VIDA vigente da nota (D-N27) — o evento E mais recente (a vida aberta pelo
--    último faturamento) e o ÚLTIMO evento da nota (E emitida / C cancelada).
--    A nota pendente cancelada é soft-deletada (D3) e o cabeçalho continua aqui
--    com `invoice_deleted` = 'S' — os eventos ficam (HIGH-3b da Onda 3).
--    Nota sem nenhum evento (sincronizada da origem) → life_event/last_kind NULL.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW `vw_invoice_life` AS
SELECT i.`tb_institution_id`,
       i.`id`        AS `tb_invoice_id`,
       i.`terminal`,
       i.`deleted`   AS `invoice_deleted`,
       le.`event`    AS `life_event`,
       lv.`event`    AS `last_event`,
       lv.`kind`     AS `last_kind`
  FROM `tb_invoice` i
  LEFT JOIN `tb_invoice_event` le
    ON le.`tb_institution_id` = i.`tb_institution_id` AND le.`tb_invoice_id` = i.`id`
   AND le.`terminal` = i.`terminal` AND le.`kind` = 'E' AND le.`deleted` = 'N'
   AND NOT EXISTS (SELECT 1 FROM `tb_invoice_event` x
                    WHERE x.`tb_institution_id` = le.`tb_institution_id` AND x.`tb_invoice_id` = le.`tb_invoice_id`
                      AND x.`terminal` = le.`terminal` AND x.`kind` = 'E' AND x.`deleted` = 'N'
                      AND x.`event` > le.`event`)
  LEFT JOIN `tb_invoice_event` lv
    ON lv.`tb_institution_id` = i.`tb_institution_id` AND lv.`tb_invoice_id` = i.`id`
   AND lv.`terminal` = i.`terminal` AND lv.`deleted` = 'N'
   AND NOT EXISTS (SELECT 1 FROM `tb_invoice_event` y
                    WHERE y.`tb_institution_id` = lv.`tb_institution_id` AND y.`tb_invoice_id` = lv.`tb_invoice_id`
                      AND y.`terminal` = lv.`terminal` AND y.`deleted` = 'N'
                      AND y.`event` > lv.`event`);

-- =====================================================================
-- VIEWs do VEREDITO DE ACESSO (costura A1 da frente auth-api — D-AU3/D-AU6/D-AU8, 2026-10-31; espelho da migration
-- 075 do setes-api; a vw_user_access com a concessão POR ESTABELECIMENTO da 076 — D-GE3). Leem as views CENTRAIS do script 70 (setes_central.vw_user_link e vw_interface_catalog) — aplicar
-- o 70 ANTES. Presença = permissão; o único leitor é a biblioteca `fiscal-api/access`. Rodar com `SET NAMES utf8mb4`.
-- =====================================================================
CREATE OR REPLACE SQL SECURITY DEFINER VIEW `vw_user_reach` AS
SELECT l.`tb_user_id`,
       l.`tb_institution_id`,
       c.`tb_interface_id`,
       c.`interface_key`,
       l.`profile`,
       c.`delegable`
  FROM `setes_central`.`vw_user_link` l
 CROSS JOIN `setes_central`.`vw_interface_catalog` c
  LEFT JOIN `tb_institution_has_interface` ihi
    ON ihi.`tb_institution_id` = l.`tb_institution_id`
   AND ihi.`tb_interface_id` = c.`tb_interface_id`
   AND ihi.`active` = 'S' AND ihi.`deleted` = 'N'
 WHERE l.`profile` = 'super'
    OR (c.`delegable` = 'S' AND l.`vendor` = 'S')
    OR (c.`delegable` = 'N' AND ihi.`tb_interface_id` IS NOT NULL);

CREATE OR REPLACE SQL SECURITY DEFINER VIEW `vw_user_access` AS
SELECT r.`tb_user_id`,
       r.`tb_institution_id`,
       r.`tb_interface_id`,
       r.`interface_key`,
       p.`id` AS `tb_privilege_id`,
       p.`description` COLLATE utf8mb4_bin AS `privilege`,
       r.`profile`,
       r.`delegable`
  FROM `vw_user_reach` r
  JOIN `setes_central`.`tb_interface_has_privilege` ihp
    ON ihp.`tb_interface_id` = r.`tb_interface_id` AND ihp.`active` = 'S' AND ihp.`deleted` = 'N'
  JOIN `setes_central`.`tb_privilege` p
    ON p.`id` = ihp.`tb_privilege_id` AND p.`deleted` = 'N'
   AND CHAR_LENGTH(p.`description`) = CHAR_LENGTH(RTRIM(p.`description`))
  LEFT JOIN `tb_user_has_privilege` g
    ON g.`tb_user_id` = r.`tb_user_id`
   AND g.`tb_institution_id` = r.`tb_institution_id`
   AND g.`tb_interface_id` = ihp.`tb_interface_id`
   AND g.`tb_privilege_id` = ihp.`tb_privilege_id`
   AND g.`active` = 'S' AND g.`deleted` = 'N'
 WHERE r.`profile` = 'super'
    OR (r.`profile` = 'admin' AND r.`delegable` = 'N')
    OR g.`tb_user_id` IS NOT NULL;

-- =====================================================================
-- VIEW da OPÇÃO de apuração do IBS/CBS do Simples (espelho da migration 078 do setes-api — D-IB127/D-IB128/D-IB129,
-- Infra-IA/prompts/prompt_fase_ibs_cbs.md §17). Só as linhas VIVAS de tb_establishment_ibscbs_assessment, sem resolver a
-- vigente (o seletor único é `ibscbsAssessmentOf`, do subpath `fiscal-api/ibscbs-assessment`); contrato das colunas no mesmo
-- subpath. SELECT simples, fundível (PADROES_BANCO §11 regra 3). Rodar com SET NAMES utf8mb4, como o bloco acima.
-- =====================================================================
CREATE OR REPLACE VIEW `vw_establishment_ibscbs_assessment` AS
SELECT a.`tb_institution_id`,
       a.`valid_from`,
       a.`assessment`
  FROM `tb_establishment_ibscbs_assessment` a
 WHERE a.`deleted` = 'N';

-- =====================================================================
-- REGISTRO DO CÁLCULO do faturamento por item (espelho da migration 082 do setes-api — D-NE248, setes-api:NFE.E1.P1.T3).
-- O faturamento registra tudo o que o motor de impostos calcula: o ICMS da operação e o diferimento (vICMSOp, pDif, vICMSDif),
-- o VALOR do IPI e o ISS retido. Todas NULL por padrão: NULL = "o motor não calculou" (nunca lido como zero).
-- =====================================================================
ALTER TABLE `tb_order_item_icms`
  ADD COLUMN IF NOT EXISTS `operation_value` DECIMAL(15,6) DEFAULT NULL AFTER `approximate_tax`,
  ADD COLUMN IF NOT EXISTS `deferred_aliq` DECIMAL(10,2) DEFAULT NULL AFTER `operation_value`,
  ADD COLUMN IF NOT EXISTS `deferred_value` DECIMAL(15,6) DEFAULT NULL AFTER `deferred_aliq`;

ALTER TABLE `tb_order_item_ipi`
  ADD COLUMN IF NOT EXISTS `tag_value` DECIMAL(15,2) DEFAULT NULL AFTER `aliq_value`;

ALTER TABLE `tb_order_item_issqn`
  ADD COLUMN IF NOT EXISTS `withheld_value` DECIMAL(10,2) DEFAULT NULL AFTER `tag_value`;

-- =====================================================================
-- CLASSIFICAÇÃO DE IBS/CBS DA MERCADORIA (espelho da migration 083 do setes-api — setes-api:IBS.E9.P3; D-IB9, D-IB133 a D-IB136).
-- Só o cClassTrib: o CST é o prefixo e nunca é guardado; sem coluna de valor (nasce com o cálculo — D-NE248).
-- `tb_tax_rule_ibscbs`: peça 1:1 da regra de tributação (presença = a regra define IBS/CBS).
-- `tb_order_item_ibscbs`: o que o item declara, gravado pelo faturamento; chave dos registros irmãos do item, sem `kind` (D-IB9).
-- =====================================================================
CREATE TABLE IF NOT EXISTS `tb_tax_rule_ibscbs` (
  `id`                   INT(11) NOT NULL COMMENT 'tb_tax_rule.id',
  `tb_institution_id`    INT(11) NOT NULL,
  `classification_code`  CHAR(6) NOT NULL COMMENT 'cClassTrib presumido (CST derivado = prefixo)',
  `created_at`           DATETIME DEFAULT NULL,
  `updated_at`           DATETIME DEFAULT NULL,
  `deleted`              CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`id`,`tb_institution_id`),
  KEY `idx_txr_ibscbs_classification` (`classification_code`),
  CONSTRAINT `fk_txr_ibscbs_rule` FOREIGN KEY (`id`,`tb_institution_id`) REFERENCES `tb_tax_rule` (`id`,`tb_institution_id`),
  CONSTRAINT `fk_txr_ibscbs_classification` FOREIGN KEY (`classification_code`)
    REFERENCES `setes_central`.`tb_tax_ibscbs_classification` (`code`),
  CONSTRAINT `ck_txr_ibscbs_code` CHECK (`classification_code` REGEXP '^[0-9]{6}$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `tb_order_item_ibscbs` (
  `tb_order_id`          INT(11) NOT NULL,
  `tb_order_item_id`     INT(11) NOT NULL,
  `tb_institution_id`    INT(11) NOT NULL,
  `terminal`             INT(11) NOT NULL DEFAULT 0,
  `classification_code`  CHAR(6) NOT NULL COMMENT 'cClassTrib declarado pelo item (CST derivado = prefixo)',
  `created_at`           DATETIME DEFAULT NULL,
  `updated_at`           DATETIME DEFAULT NULL,
  `deleted`              CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_order_id`, `tb_order_item_id`, `tb_institution_id`, `terminal`),
  CONSTRAINT `ck_order_item_ibscbs_code` CHECK (`classification_code` REGEXP '^[0-9]{6}$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================================
-- IBS/CBS do Simples no DAS (migration 084 do setes-api — passo setes-api:IBS.E9.P5; D-IB138 a D-IB141).
-- O percentual do mês por estabelecimento; a atividade (cAtivSN) padrão do estabelecimento e a exceção da mercadoria;
-- o que o item do Simples declara (sem `kind`, D-IB9; valores gravados pelo cálculo do mesmo passo, D-NE248).
-- =====================================================================
-- 1. O percentual (alíquota efetiva) do Simples de um estabelecimento num mês — pIBSSN e pCBSSN da NF-e (RF-SN-13, RF-SN-29).
--    O mês é 'AAAA-MM' (molde da 051). Sem anexo por ora (D-IB138). Escrita só pela peça @shared/ibscbs-simples-rate.
CREATE TABLE IF NOT EXISTS `tb_establishment_simples_rate` (
  `tb_institution_id` INT NOT NULL,
  `competence`        CHAR(7) NOT NULL COMMENT 'Mês de apuração, AAAA-MM',
  `ibs_rate`          DECIMAL(7,4) NOT NULL COMMENT 'pIBSSN: percentual efetivo do IBS no Simples (0 a 100, até 4 casas)',
  `cbs_rate`          DECIMAL(7,4) NOT NULL COMMENT 'pCBSSN: percentual efetivo da CBS no Simples (0 a 100, até 4 casas)',
  `tb_user_id`        INT NOT NULL COMMENT 'Quem cadastrou o percentual (fato editado por gente)',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `competence`),
  CONSTRAINT `fk_establishment_simples_rate_institution`
    FOREIGN KEY (`tb_institution_id`)
    REFERENCES `setes_central`.`tb_institution` (`id`)
    ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE `tb_establishment_simples_rate`
  ADD CONSTRAINT IF NOT EXISTS `ck_establishment_simples_rate_competence`
    CHECK (`competence` REGEXP '^[0-9]{4}-(0[1-9]|1[0-2])$');

ALTER TABLE `tb_establishment_simples_rate`
  ADD CONSTRAINT IF NOT EXISTS `ck_establishment_simples_rate_range`
    CHECK (`ibs_rate` BETWEEN 0 AND 100 AND `cbs_rate` BETWEEN 0 AND 100);

-- 2. Atividade PADRÃO do estabelecimento (cAtivSN, I17d): a linha do próprio emitente em `tb_entity_tax` (id = institution).
--    NULL = sem padrão cadastrado (vale 01 no faturamento: A-IB138b).
ALTER TABLE `tb_entity_tax`
  ADD COLUMN IF NOT EXISTS `simples_activity` CHAR(2) DEFAULT NULL
    COMMENT 'cAtivSN padrão do estabelecimento (Simples, NF-e 2027): 01 revenda e industrializados · 02 demais bens · 03/04 Zona Franca. NULL = 01'
    AFTER `simples_assessment`;

ALTER TABLE `tb_entity_tax`
  ADD CONSTRAINT IF NOT EXISTS `ck_entity_tax_simples_activity`
    CHECK (`simples_activity` IS NULL OR `simples_activity` COLLATE utf8mb4_bin IN ('01', '02', '03', '04'));

-- 3. EXCEÇÃO da mercadoria: NULL = herda a do estabelecimento (D-IB139).
ALTER TABLE `tb_merchandise`
  ADD COLUMN IF NOT EXISTS `simples_activity` CHAR(2) DEFAULT NULL
    COMMENT 'cAtivSN desta mercadoria quando difere do padrão do estabelecimento (NULL = herda)';

ALTER TABLE `tb_merchandise`
  ADD CONSTRAINT IF NOT EXISTS `ck_merchandise_simples_activity`
    CHECK (`simples_activity` IS NULL OR `simples_activity` COLLATE utf8mb4_bin IN ('01', '02', '03', '04'));

-- 4. O que o item do Simples declara — gravado pelo faturamento (única escrita: `persistItemTaxes`). Chave dos registros
--    irmãos do item, SEM `kind` (D-IB9; D-NE220 garante o id único). Registro histórico: sem FK; os CHECKs guardam o formato.
--    Os percentuais ficam COPIADOS do mês usado (a nota não muda se o cadastro mudar depois).
CREATE TABLE IF NOT EXISTS `tb_order_item_ibscbs_simples` (
  `tb_order_id`       INT(11) NOT NULL,
  `tb_order_item_id`  INT(11) NOT NULL,
  `tb_institution_id` INT(11) NOT NULL,
  `terminal`          INT(11) NOT NULL DEFAULT 0,
  `activity_code`     CHAR(2) NOT NULL COMMENT 'cAtivSN declarado pelo item',
  `competence`        CHAR(7) NOT NULL COMMENT 'Mês do percentual usado, AAAA-MM',
  `ibs_rate`          DECIMAL(7,4) NOT NULL COMMENT 'pIBSSN usado (%)',
  `cbs_rate`          DECIMAL(7,4) NOT NULL COMMENT 'pCBSSN usado (%)',
  `base_value`        DECIMAL(15,2) NOT NULL COMMENT 'Base do item (receita da operação do item, RF-SN-03)',
  `ibs_value`         DECIMAL(15,2) NOT NULL COMMENT 'vIBSSN',
  `cbs_value`         DECIMAL(15,2) NOT NULL COMMENT 'vCBSSN',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_order_id`, `tb_order_item_id`, `tb_institution_id`, `terminal`),
  CONSTRAINT `ck_order_item_ibscbs_simples_activity` CHECK (`activity_code` COLLATE utf8mb4_bin IN ('01', '02', '03', '04')),
  CONSTRAINT `ck_order_item_ibscbs_simples_competence` CHECK (`competence` REGEXP '^[0-9]{4}-(0[1-9]|1[0-2])$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- IBS.E9.P4 (migration 085) — IBS/CBS do regime regular: o que o motor calculou, por tributo, e a base do item.
-- 1. O que o motor calculou para UM tributo do item — gravado pelo faturamento (única escrita: `persistItemTaxes`).
CREATE TABLE IF NOT EXISTS `tb_order_item_ibscbs_tax` (
  `tb_order_id`       INT(11) NOT NULL,
  `tb_order_item_id`  INT(11) NOT NULL,
  `tb_institution_id` INT(11) NOT NULL,
  `terminal`          INT(11) NOT NULL DEFAULT 0,
  `tax`               CHAR(1) NOT NULL COMMENT 'U = IBS da UF · M = IBS do município · C = CBS',
  `nominal_rate`      DECIMAL(7,4) NOT NULL COMMENT 'pIBSUF / pIBSMun / pCBS: alíquota nominal vigente na emissão (0 a 100, até 4 casas)',
  `reduction_rate`    DECIMAL(7,4) DEFAULT NULL COMMENT 'pRedAliq: redução do cClassTrib (NULL = sem o grupo gRed)',
  `effective_rate`    DECIMAL(7,4) NOT NULL COMMENT 'pAliqEfet: alíquota efetiva (igual à nominal sem redução)',
  `tax_value`         DECIMAL(15,2) NOT NULL COMMENT 'vIBSUF / vIBSMun / vCBS',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_order_id`, `tb_order_item_id`, `tb_institution_id`, `terminal`, `tax`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE `tb_order_item_ibscbs_tax`
  ADD CONSTRAINT IF NOT EXISTS `ck_order_item_ibscbs_tax_tax`
    CHECK (`tax` COLLATE utf8mb4_bin IN ('U', 'M', 'C'));

ALTER TABLE `tb_order_item_ibscbs_tax`
  ADD CONSTRAINT IF NOT EXISTS `ck_order_item_ibscbs_tax_range`
    CHECK (`nominal_rate` BETWEEN 0 AND 100 AND `effective_rate` BETWEEN 0 AND 100
           AND (`reduction_rate` IS NULL OR `reduction_rate` BETWEEN 0 AND 100));

ALTER TABLE `tb_order_item_ibscbs_tax`
  ADD CONSTRAINT IF NOT EXISTS `ck_order_item_ibscbs_tax_effective`
    CHECK (`effective_rate` <= `nominal_rate`);

-- 2. A base de cálculo do item (vBC) — NULL = o item não foi calculado (as linhas da 083 continuam válidas).
ALTER TABLE `tb_order_item_ibscbs`
  ADD COLUMN IF NOT EXISTS `base_value` DECIMAL(15,2) DEFAULT NULL
    COMMENT 'vBC do item no regime regular, um por item (NULL = não calculado)' AFTER `classification_code`;

-- NFE.E1.P6 (migration 088 do setes-api) — CONTROLE DE SEQUÊNCIA DE NOTAS: uma linha por número (estabelecimento, modelo, série,
-- ambiente e número), com a situação que o FISCO registrou — A autorizada · C cancelada · D denegada · I inutilizada (o I só é
-- gravado pelo NFE.E1.P8). Modelo da `TB_CTRL_NF` do ERP Desktop (D-NE300), sem o emissor e com o ambiente e a vida da nota. O ERP
-- web COPIA do banco fiscal, por leitura publicada (D-NE259); nenhuma linha nasce sem o ok do fisco (D-NE301: não há "pendente").
-- Sem `id` próprio: a chave é o número (precedente: `tb_financial_bills`). CHECK nomeados e BINÁRIOS; o boot do setes-api confere
-- cada um pelo NOME em cada schema vivo (`assertInvoiceSequenceControlChecks`). Único escritor: `@shared/invoice-sequence-control`.
CREATE TABLE IF NOT EXISTS `tb_invoice_sequence_control` (
  `tb_institution_id` INT(11) NOT NULL,
  `model`             CHAR(2) NOT NULL COMMENT 'Modelo do documento: 55 (NF-e) ou 65 (NFC-e). Hoje só o 55 é gravado',
  `serie`             SMALLINT UNSIGNED NOT NULL COMMENT 'Série, de 0 a 999',
  `environment`       CHAR(1) NOT NULL COMMENT 'H = homologação · P = produção (sequências separadas)',
  `number`            INT UNSIGNED NOT NULL COMMENT 'Número da nota (nNF), de 1 a 999999999',
  `situation`         CHAR(1) NOT NULL COMMENT 'A = autorizada · C = cancelada · D = denegada · I = inutilizada',
  `tb_invoice_id`     INT(11) DEFAULT NULL COMMENT 'A nota dona do número (NULL só na inutilizada)',
  `terminal`          INT(11) DEFAULT NULL COMMENT 'Terminal da nota',
  `life_event`        INT(11) DEFAULT NULL COMMENT 'Evento E que abriu a vida da nota a que o número pertence',
  `access_key`        CHAR(44) DEFAULT NULL COMMENT 'Chave de acesso do documento (NULL na inutilizada)',
  `dt_record`         DATETIME DEFAULT NULL COMMENT 'Instante (UTC) da voz do fisco que sustenta a situação gravada',
  `note`              VARCHAR(100) DEFAULT NULL,
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `model`, `serie`, `environment`, `number`),
  KEY `idx_invoice_sequence_control_invoice` (`tb_institution_id`, `tb_invoice_id`, `terminal`),
  CONSTRAINT `ck_invoice_sequence_control_model` CHECK (`model` COLLATE utf8mb4_bin IN ('55', '65')),
  CONSTRAINT `ck_invoice_sequence_control_serie` CHECK (`serie` BETWEEN 0 AND 999),
  CONSTRAINT `ck_invoice_sequence_control_environment` CHECK (`environment` COLLATE utf8mb4_bin IN ('H', 'P')),
  CONSTRAINT `ck_invoice_sequence_control_number` CHECK (`number` BETWEEN 1 AND 999999999),
  CONSTRAINT `ck_invoice_sequence_control_situation` CHECK (`situation` COLLATE utf8mb4_bin IN ('A', 'C', 'D', 'I')),
  CONSTRAINT `ck_invoice_sequence_control_void_invoice` CHECK ((`situation` COLLATE utf8mb4_bin = 'I') = (`tb_invoice_id` IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- IBS.E9.P2 (migration 092 do setes-api) — ATO da conferência dos títulos da NFS-e com os valores do fisco: a ciência ou o título
-- complementar sobre um diverge-maior, um por tentativa conferida (D-IB148, D-IB150). O veredito é calculado na leitura, nunca
-- gravado. Só INSERT; único escritor: @shared/service-title-check (cerca ibs-e9-p2-act-fence.test.ts).
CREATE TABLE IF NOT EXISTS). Espelho no canônico (`sql/03_schema_cliente_ddl.sql`) no MESMO passo.
CREATE TABLE IF NOT EXISTS `tb_invoice_title_check_act` (
  `tb_institution_id` INT(11) NOT NULL,
  `tb_invoice_id`     INT(11) NOT NULL COMMENT 'A nota (= tb_order_id do pedido)',
  `terminal`          INT(11) NOT NULL DEFAULT 0,
  `attempt`           INT(11) NOT NULL COMMENT 'Tentativa conferida da NFS-e (contínua pela nota, atravessa as vidas)',
  `life_event`        INT(11) NOT NULL COMMENT 'Evento E que abriu a vida da tentativa',
  `act_kind`          VARCHAR(12) NOT NULL COMMENT 'acknowledged = ciência · complement = título complementar',
  `total_invoice_value` DECIMAL(17,2) NOT NULL COMMENT 'vTotNF que o fisco devolveu, visto no ato',
  `ibs_total_value`   DECIMAL(17,2) NOT NULL COMMENT 'vIBSTot visto no ato',
  `cbs_value`         DECIMAL(17,2) NOT NULL COMMENT 'vCBS visto no ato',
  `erp_net_value`     DECIMAL(17,2) NOT NULL COMMENT 'Líquido que o ERP calculou para a DPS (D-IB153), visto no ato',
  `complements_value` DECIMAL(17,2) NOT NULL COMMENT 'Complementos já gerados antes do ato (D-IB150)',
  `difference_value`  DECIMAL(17,2) NOT NULL COMMENT 'vTotNF − (líquido + complementos), maior que 0,01 (só diverge-maior tem ato)',
  `complement_parcel` INT(11) DEFAULT NULL COMMENT 'Parcela gerada pelo complemento (NULL na ciência)',
  `tb_user_id`        INT(11) NOT NULL COMMENT 'Quem fez o ato',
  `created_at`        DATETIME DEFAULT NULL,
  `updated_at`        DATETIME DEFAULT NULL,
  `deleted`           CHAR(1) NOT NULL DEFAULT 'N',
  PRIMARY KEY (`tb_institution_id`, `tb_invoice_id`, `terminal`, `attempt`),
  CONSTRAINT `ck_invoice_title_check_act_kind`
    CHECK (`act_kind` COLLATE utf8mb4_bin IN ('acknowledged', 'complement')),
  CONSTRAINT `ck_invoice_title_check_act_parcel`
    CHECK ((`act_kind` COLLATE utf8mb4_bin = 'complement') = (`complement_parcel` IS NOT NULL)),
  CONSTRAINT `ck_invoice_title_check_act_difference`
    CHECK (`difference_value` > 0.01)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
