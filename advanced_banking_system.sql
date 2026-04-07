BEGIN
    FOR t IN (SELECT table_name FROM user_tables) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS';
    END LOOP;
    FOR s IN (SELECT sequence_name FROM user_sequences) LOOP
        EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
    END LOOP;
    FOR v IN (SELECT view_name FROM user_views) LOOP
        EXECUTE IMMEDIATE 'DROP VIEW ' || v.view_name;
    END LOOP;
    FOR ty IN (SELECT type_name FROM user_types WHERE typecode = 'OBJECT') LOOP
        EXECUTE IMMEDIATE 'DROP TYPE ' || ty.type_name || ' FORCE';
    END LOOP;
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE TABLE branches (
    branch_id       NUMBER PRIMARY KEY,
    branch_code     VARCHAR2(10) UNIQUE NOT NULL,
    branch_name     VARCHAR2(100) NOT NULL,
    city            VARCHAR2(50),
    state           VARCHAR2(50),
    ifsc            VARCHAR2(20) UNIQUE,
    manager_id      NUMBER,
    status          VARCHAR2(20) DEFAULT 'ACTIVE'
);

CREATE TABLE users (
    user_id         NUMBER PRIMARY KEY,
    username        VARCHAR2(50) UNIQUE NOT NULL,
    password_hash   VARCHAR2(256) NOT NULL,
    salt            VARCHAR2(64) NOT NULL,
    role            VARCHAR2(20) NOT NULL,
    branch_id       NUMBER REFERENCES branches(branch_id),
    failed_attempts NUMBER DEFAULT 0,
    locked_until    DATE,
    last_login      DATE,
    created_at      DATE DEFAULT SYSDATE,
    status          VARCHAR2(20) DEFAULT 'ACTIVE',
    CONSTRAINT chk_user_role CHECK (role IN ('SUPER_ADMIN','ADMIN','TELLER','AUDITOR','CUSTOMER'))
);

CREATE TABLE customers (
    customer_id     NUMBER PRIMARY KEY,
    user_id         NUMBER UNIQUE REFERENCES users(user_id),
    full_name       VARCHAR2(150) NOT NULL,
    dob             DATE,
    gender          VARCHAR2(10),
    pan_number      VARCHAR2(10) UNIQUE,
    aadhaar         VARCHAR2(12) UNIQUE,
    email           VARCHAR2(100) UNIQUE,
    phone           VARCHAR2(15) NOT NULL,
    address         VARCHAR2(300),
    kyc_status      VARCHAR2(20) DEFAULT 'PENDING',
    risk_score      NUMBER(5,2) DEFAULT 0,
    segment         VARCHAR2(20) DEFAULT 'STANDARD',
    branch_id       NUMBER REFERENCES branches(branch_id),
    created_at      DATE DEFAULT SYSDATE,
    status          VARCHAR2(20) DEFAULT 'ACTIVE',
    CONSTRAINT chk_segment CHECK (segment IN ('STANDARD','SILVER','GOLD','PLATINUM','PRIORITY'))
);

CREATE TABLE account_types (
    type_id         NUMBER PRIMARY KEY,
    type_code       VARCHAR2(20) UNIQUE NOT NULL,
    type_name       VARCHAR2(100),
    min_balance     NUMBER(12,2) DEFAULT 0,
    interest_rate   NUMBER(5,4) DEFAULT 0,
    txn_limit_daily NUMBER(12,2),
    overdraft_limit NUMBER(12,2) DEFAULT 0,
    description     VARCHAR2(300)
);

CREATE TABLE accounts (
    account_id      NUMBER PRIMARY KEY,
    account_no      VARCHAR2(20) UNIQUE NOT NULL,
    customer_id     NUMBER NOT NULL REFERENCES customers(customer_id),
    branch_id       NUMBER REFERENCES branches(branch_id),
    type_id         NUMBER REFERENCES account_types(type_id),
    balance         NUMBER(14,2) DEFAULT 0,
    hold_amount     NUMBER(14,2) DEFAULT 0,
    lien_amount     NUMBER(14,2) DEFAULT 0,
    currency        VARCHAR2(5) DEFAULT 'INR',
    nominee_name    VARCHAR2(100),
    opened_at       DATE DEFAULT SYSDATE,
    closed_at       DATE,
    last_txn        DATE,
    maturity_date   DATE,
    status          VARCHAR2(20) DEFAULT 'ACTIVE',
    CONSTRAINT chk_acc_status CHECK (status IN ('ACTIVE','LOCKED','FROZEN','DORMANT','CLOSED'))
);

CREATE TABLE transactions (
    txn_id          NUMBER PRIMARY KEY,
    txn_ref         VARCHAR2(30) UNIQUE NOT NULL,
    acc_id          NUMBER NOT NULL REFERENCES accounts(account_id),
    counterpart_acc NUMBER REFERENCES accounts(account_id),
    txn_type        VARCHAR2(30) NOT NULL,
    channel         VARCHAR2(20) DEFAULT 'BRANCH',
    amount          NUMBER(14,2) NOT NULL,
    currency        VARCHAR2(5) DEFAULT 'INR',
    fx_rate         NUMBER(10,6) DEFAULT 1,
    balance_before  NUMBER(14,2),
    balance_after   NUMBER(14,2),
    description     VARCHAR2(300),
    reference_no    VARCHAR2(50),
    initiated_by    VARCHAR2(50),
    approved_by     VARCHAR2(50),
    txn_date        DATE DEFAULT SYSDATE,
    value_date      DATE,
    status          VARCHAR2(20) DEFAULT 'SUCCESS',
    reversal_of     NUMBER REFERENCES transactions(txn_id),
    CONSTRAINT chk_txn_type CHECK (txn_type IN ('DEPOSIT','WITHDRAWAL','TRANSFER_DR','TRANSFER_CR','EMI_DEBIT','INTEREST_CREDIT','FEE_DEBIT','REVERSAL','LIEN_DEBIT'))
);

CREATE TABLE beneficiaries (
    beneficiary_id  NUMBER PRIMARY KEY,
    customer_id     NUMBER NOT NULL REFERENCES customers(customer_id),
    ben_name        VARCHAR2(150) NOT NULL,
    ben_account_no  VARCHAR2(20) NOT NULL,
    ben_ifsc        VARCHAR2(20),
    bank_name       VARCHAR2(100),
    daily_limit     NUMBER(12,2) DEFAULT 100000,
    added_at        DATE DEFAULT SYSDATE,
    status          VARCHAR2(20) DEFAULT 'ACTIVE'
);

CREATE TABLE standing_instructions (
    si_id           NUMBER PRIMARY KEY,
    from_acc        NUMBER NOT NULL REFERENCES accounts(account_id),
    to_acc          NUMBER NOT NULL REFERENCES accounts(account_id),
    amount          NUMBER(12,2) NOT NULL,
    frequency       VARCHAR2(20) NOT NULL,
    next_run        DATE,
    end_date        DATE,
    description     VARCHAR2(200),
    status          VARCHAR2(20) DEFAULT 'ACTIVE',
    CONSTRAINT chk_freq CHECK (frequency IN ('DAILY','WEEKLY','MONTHLY','QUARTERLY','YEARLY'))
);

CREATE TABLE loans (
    loan_id         NUMBER PRIMARY KEY,
    loan_ref        VARCHAR2(20) UNIQUE NOT NULL,
    customer_id     NUMBER NOT NULL REFERENCES customers(customer_id),
    account_id      NUMBER REFERENCES accounts(account_id),
    branch_id       NUMBER REFERENCES branches(branch_id),
    loan_type       VARCHAR2(30) NOT NULL,
    principal       NUMBER(14,2) NOT NULL,
    outstanding     NUMBER(14,2),
    interest_rate   NUMBER(6,4) NOT NULL,
    tenure_months   NUMBER NOT NULL,
    emi_amount      NUMBER(12,2),
    disbursed_at    DATE,
    maturity_date   DATE,
    collateral      VARCHAR2(300),
    approved_by     VARCHAR2(50),
    status          VARCHAR2(20) DEFAULT 'PENDING',
    CONSTRAINT chk_loan_type CHECK (loan_type IN ('HOME','PERSONAL','AUTO','EDUCATION','BUSINESS','GOLD','OVERDRAFT'))
);

CREATE TABLE emi_schedule (
    emi_id          NUMBER PRIMARY KEY,
    loan_id         NUMBER NOT NULL REFERENCES loans(loan_id),
    emi_number      NUMBER NOT NULL,
    due_date        DATE NOT NULL,
    principal_comp  NUMBER(12,2),
    interest_comp   NUMBER(12,2),
    emi_amount      NUMBER(12,2) NOT NULL,
    paid_amount     NUMBER(12,2) DEFAULT 0,
    paid_date       DATE,
    penalty         NUMBER(12,2) DEFAULT 0,
    status          VARCHAR2(20) DEFAULT 'PENDING',
    CONSTRAINT chk_emi_status CHECK (status IN ('PENDING','PAID','OVERDUE','PARTIAL','WAIVED'))
);

CREATE TABLE fixed_deposits (
    fd_id           NUMBER PRIMARY KEY,
    fd_ref          VARCHAR2(20) UNIQUE NOT NULL,
    customer_id     NUMBER NOT NULL REFERENCES customers(customer_id),
    account_id      NUMBER REFERENCES accounts(account_id),
    principal       NUMBER(14,2) NOT NULL,
    rate            NUMBER(6,4) NOT NULL,
    tenure_days     NUMBER NOT NULL,
    maturity_amount NUMBER(14,2),
    opened_at       DATE DEFAULT SYSDATE,
    maturity_date   DATE,
    payout_type     VARCHAR2(20) DEFAULT 'ON_MATURITY',
    auto_renew      VARCHAR2(1) DEFAULT 'N',
    tds_applicable  VARCHAR2(1) DEFAULT 'Y',
    status          VARCHAR2(20) DEFAULT 'ACTIVE'
);

CREATE TABLE cards (
    card_id         NUMBER PRIMARY KEY,
    card_no         VARCHAR2(20) UNIQUE NOT NULL,
    card_type       VARCHAR2(20) NOT NULL,
    account_id      NUMBER REFERENCES accounts(account_id),
    customer_id     NUMBER NOT NULL REFERENCES customers(customer_id),
    credit_limit    NUMBER(12,2),
    available_limit NUMBER(12,2),
    expiry_date     DATE,
    cvv_hash        VARCHAR2(64),
    pin_hash        VARCHAR2(64),
    issued_at       DATE DEFAULT SYSDATE,
    international   VARCHAR2(1) DEFAULT 'N',
    contactless     VARCHAR2(1) DEFAULT 'Y',
    status          VARCHAR2(20) DEFAULT 'ACTIVE',
    CONSTRAINT chk_card_type CHECK (card_type IN ('DEBIT','CREDIT','PREPAID'))
);

CREATE TABLE card_transactions (
    card_txn_id     NUMBER PRIMARY KEY,
    card_id         NUMBER NOT NULL REFERENCES cards(card_id),
    merchant_name   VARCHAR2(200),
    merchant_cat    VARCHAR2(50),
    amount          NUMBER(12,2) NOT NULL,
    currency        VARCHAR2(5) DEFAULT 'INR',
    fx_rate         NUMBER(10,6) DEFAULT 1,
    txn_date        DATE DEFAULT SYSDATE,
    auth_code       VARCHAR2(20),
    channel         VARCHAR2(20),
    status          VARCHAR2(20) DEFAULT 'APPROVED'
);

CREATE TABLE interest_rates (
    rate_id         NUMBER PRIMARY KEY,
    product_type    VARCHAR2(30) NOT NULL,
    tier_from       NUMBER(14,2),
    tier_to         NUMBER(14,2),
    rate            NUMBER(6,4) NOT NULL,
    effective_from  DATE NOT NULL,
    effective_to    DATE,
    status          VARCHAR2(20) DEFAULT 'ACTIVE'
);

CREATE TABLE charges (
    charge_id       NUMBER PRIMARY KEY,
    charge_code     VARCHAR2(30) UNIQUE NOT NULL,
    charge_name     VARCHAR2(100),
    charge_type     VARCHAR2(20),
    amount          NUMBER(10,2),
    percentage      NUMBER(6,4),
    min_charge      NUMBER(10,2),
    max_charge      NUMBER(10,2),
    gst_rate        NUMBER(5,4) DEFAULT 0.18,
    status          VARCHAR2(20) DEFAULT 'ACTIVE'
);

CREATE TABLE fraud_rules (
    rule_id         NUMBER PRIMARY KEY,
    rule_name       VARCHAR2(100) NOT NULL,
    condition_type  VARCHAR2(50),
    threshold_amt   NUMBER(14,2),
    threshold_count NUMBER,
    time_window_min NUMBER,
    action          VARCHAR2(50),
    severity        VARCHAR2(20),
    status          VARCHAR2(20) DEFAULT 'ACTIVE'
);

CREATE TABLE fraud_alerts (
    alert_id        NUMBER PRIMARY KEY,
    rule_id         NUMBER REFERENCES fraud_rules(rule_id),
    acc_id          NUMBER REFERENCES accounts(account_id),
    txn_id          NUMBER REFERENCES transactions(txn_id),
    alert_type      VARCHAR2(50),
    amount          NUMBER(14,2),
    risk_score      NUMBER(5,2),
    reason          VARCHAR2(500),
    action_taken    VARCHAR2(100),
    reviewed_by     VARCHAR2(50),
    alert_date      DATE DEFAULT SYSDATE,
    status          VARCHAR2(20) DEFAULT 'OPEN'
);

CREATE TABLE notifications (
    notif_id        NUMBER PRIMARY KEY,
    customer_id     NUMBER REFERENCES customers(customer_id),
    notif_type      VARCHAR2(30),
    channel         VARCHAR2(20),
    subject         VARCHAR2(200),
    message         VARCHAR2(1000),
    sent_at         DATE DEFAULT SYSDATE,
    status          VARCHAR2(20) DEFAULT 'SENT'
);

CREATE TABLE audit_logs (
    log_id          NUMBER PRIMARY KEY,
    session_user    VARCHAR2(50),
    action          VARCHAR2(100),
    table_name      VARCHAR2(50),
    record_id       NUMBER,
    old_value       VARCHAR2(2000),
    new_value       VARCHAR2(2000),
    ip_address      VARCHAR2(50),
    log_date        DATE DEFAULT SYSDATE,
    severity        VARCHAR2(20) DEFAULT 'INFO'
);

CREATE TABLE gl_entries (
    gl_id           NUMBER PRIMARY KEY,
    txn_id          NUMBER REFERENCES transactions(txn_id),
    gl_code         VARCHAR2(20) NOT NULL,
    dr_cr           VARCHAR2(2) NOT NULL,
    amount          NUMBER(14,2) NOT NULL,
    currency        VARCHAR2(5) DEFAULT 'INR',
    entry_date      DATE DEFAULT SYSDATE,
    narration       VARCHAR2(300),
    CONSTRAINT chk_dr_cr CHECK (dr_cr IN ('DR','CR'))
);

CREATE TABLE session_log (
    session_id      NUMBER PRIMARY KEY,
    username        VARCHAR2(50),
    login_time      DATE,
    logout_time     DATE,
    ip_address      VARCHAR2(50),
    device_info     VARCHAR2(200),
    status          VARCHAR2(20)
);

CREATE SEQUENCE branch_seq START WITH 1;
CREATE SEQUENCE user_seq START WITH 100;
CREATE SEQUENCE cust_seq START WITH 1000;
CREATE SEQUENCE acc_seq START WITH 10000001;
CREATE SEQUENCE txn_seq START WITH 900000001;
CREATE SEQUENCE loan_seq START WITH 5000001;
CREATE SEQUENCE emi_seq START WITH 1;
CREATE SEQUENCE log_seq START WITH 1;
CREATE SEQUENCE fraud_seq START WITH 1;
CREATE SEQUENCE alert_seq START WITH 1;
CREATE SEQUENCE notif_seq START WITH 1;
CREATE SEQUENCE gl_seq START WITH 1;
CREATE SEQUENCE session_seq START WITH 1;
CREATE SEQUENCE fd_seq START WITH 3000001;
CREATE SEQUENCE card_seq START WITH 7000001;
CREATE SEQUENCE card_txn_seq START WITH 1;
CREATE SEQUENCE si_seq START WITH 1;
CREATE SEQUENCE ben_seq START WITH 1;
CREATE SEQUENCE rate_seq START WITH 1;
CREATE SEQUENCE charge_seq START WITH 1;
CREATE SEQUENCE frule_seq START WITH 1;
CREATE SEQUENCE acc_type_seq START WITH 1;

CREATE OR REPLACE PACKAGE bank_core AS

    PROCEDURE init_system;

    PROCEDURE register_user(p_username VARCHAR2, p_password VARCHAR2, p_role VARCHAR2, p_branch_id NUMBER DEFAULT NULL);
    PROCEDURE login(p_username VARCHAR2, p_password VARCHAR2, p_ip VARCHAR2 DEFAULT NULL);
    PROCEDURE logout;
    PROCEDURE change_password(p_old_pass VARCHAR2, p_new_pass VARCHAR2);
    PROCEDURE unlock_user(p_username VARCHAR2);

    PROCEDURE add_customer(
        p_name VARCHAR2, p_dob DATE, p_gender VARCHAR2,
        p_pan VARCHAR2, p_aadhaar VARCHAR2, p_email VARCHAR2,
        p_phone VARCHAR2, p_address VARCHAR2, p_branch_id NUMBER
    );
    PROCEDURE update_kyc(p_customer_id NUMBER, p_status VARCHAR2);
    PROCEDURE update_risk_score(p_customer_id NUMBER);
    PROCEDURE upgrade_segment(p_customer_id NUMBER);

    PROCEDURE open_account(p_customer_id NUMBER, p_type_code VARCHAR2, p_branch_id NUMBER DEFAULT NULL);
    PROCEDURE close_account(p_account_id NUMBER, p_reason VARCHAR2);
    PROCEDURE lock_account(p_account_id NUMBER, p_reason VARCHAR2);
    PROCEDURE unlock_account(p_account_id NUMBER);
    PROCEDURE freeze_account(p_account_id NUMBER, p_reason VARCHAR2);
    PROCEDURE mark_dormant;
    PROCEDURE place_lien(p_account_id NUMBER, p_amount NUMBER, p_reason VARCHAR2);
    PROCEDURE release_lien(p_account_id NUMBER, p_amount NUMBER);

    PROCEDURE deposit(p_account_id NUMBER, p_amount NUMBER, p_channel VARCHAR2 DEFAULT 'BRANCH', p_desc VARCHAR2 DEFAULT NULL);
    PROCEDURE withdraw(p_account_id NUMBER, p_amount NUMBER, p_channel VARCHAR2 DEFAULT 'BRANCH', p_desc VARCHAR2 DEFAULT NULL);
    PROCEDURE transfer(p_from_acc NUMBER, p_to_acc NUMBER, p_amount NUMBER, p_channel VARCHAR2 DEFAULT 'BRANCH', p_desc VARCHAR2 DEFAULT NULL);
    PROCEDURE reverse_transaction(p_txn_id NUMBER, p_reason VARCHAR2);
    PROCEDURE bulk_transfer(p_from_acc NUMBER, p_amounts VARCHAR2, p_to_accounts VARCHAR2);

    PROCEDURE apply_loan(
        p_customer_id NUMBER, p_loan_type VARCHAR2,
        p_amount NUMBER, p_rate NUMBER, p_tenure NUMBER,
        p_account_id NUMBER DEFAULT NULL, p_collateral VARCHAR2 DEFAULT NULL
    );
    PROCEDURE approve_loan(p_loan_id NUMBER);
    PROCEDURE disburse_loan(p_loan_id NUMBER);
    PROCEDURE generate_emi_schedule(p_loan_id NUMBER);
    PROCEDURE pay_emi(p_loan_id NUMBER, p_amount NUMBER, p_account_id NUMBER DEFAULT NULL);
    PROCEDURE process_overdue_emis;
    PROCEDURE foreclose_loan(p_loan_id NUMBER, p_account_id NUMBER);

    PROCEDURE open_fd(p_customer_id NUMBER, p_account_id NUMBER, p_amount NUMBER, p_tenure_days NUMBER, p_auto_renew VARCHAR2 DEFAULT 'N');
    PROCEDURE close_fd(p_fd_id NUMBER, p_premature VARCHAR2 DEFAULT 'N');
    PROCEDURE process_fd_maturity;

    PROCEDURE issue_card(p_customer_id NUMBER, p_account_id NUMBER, p_card_type VARCHAR2, p_credit_limit NUMBER DEFAULT NULL);
    PROCEDURE block_card(p_card_id NUMBER, p_reason VARCHAR2);
    PROCEDURE card_transaction(p_card_id NUMBER, p_merchant VARCHAR2, p_amount NUMBER, p_currency VARCHAR2 DEFAULT 'INR');

    PROCEDURE add_beneficiary(p_customer_id NUMBER, p_name VARCHAR2, p_acc_no VARCHAR2, p_ifsc VARCHAR2, p_bank VARCHAR2);
    PROCEDURE setup_standing_instruction(p_from_acc NUMBER, p_to_acc NUMBER, p_amount NUMBER, p_frequency VARCHAR2, p_start_date DATE, p_end_date DATE);
    PROCEDURE process_standing_instructions;

    PROCEDURE apply_daily_interest;
    PROCEDURE apply_charges(p_account_id NUMBER, p_charge_code VARCHAR2);
    PROCEDURE apply_min_balance_penalty;

    PROCEDURE fraud_check(p_acc_id NUMBER, p_amount NUMBER, p_txn_type VARCHAR2);
    PROCEDURE review_fraud_alert(p_alert_id NUMBER, p_action VARCHAR2, p_reviewer VARCHAR2);

    PROCEDURE mini_statement(p_account_id NUMBER, p_rows NUMBER DEFAULT 10);
    PROCEDURE account_summary(p_customer_id NUMBER);
    PROCEDURE loan_statement(p_loan_id NUMBER);
    PROCEDURE fd_summary(p_customer_id NUMBER);
    PROCEDURE generate_ledger_report(p_from_date DATE, p_to_date DATE);
    PROCEDURE customer_360(p_customer_id NUMBER);

END bank_core;
/

CREATE OR REPLACE PACKAGE BODY bank_core AS

    g_user          VARCHAR2(50);
    g_role          VARCHAR2(20);
    g_branch_id     NUMBER;
    g_session_id    NUMBER;

    FUNCTION hash_password(p_pass VARCHAR2, p_salt VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN RAWTOHEX(DBMS_CRYPTO.HASH(
            UTL_RAW.CAST_TO_RAW(p_pass || p_salt),
            DBMS_CRYPTO.HASH_SH256
        ));
    END;

    FUNCTION gen_salt RETURN VARCHAR2 IS
    BEGIN
        RETURN RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(16));
    END;

    FUNCTION gen_txn_ref RETURN VARCHAR2 IS
    BEGIN
        RETURN 'TXN' || TO_CHAR(SYSDATE,'YYYYMMDD') || LPAD(txn_seq.NEXTVAL,10,'0');
    END;

    FUNCTION gen_account_no RETURN VARCHAR2 IS
    BEGIN
        RETURN LPAD(acc_seq.NEXTVAL,12,'0');
    END;

    FUNCTION gen_loan_ref RETURN VARCHAR2 IS
    BEGIN
        RETURN 'LN' || TO_CHAR(SYSDATE,'YYYY') || LPAD(loan_seq.NEXTVAL,8,'0');
    END;

    FUNCTION gen_fd_ref RETURN VARCHAR2 IS
    BEGIN
        RETURN 'FD' || TO_CHAR(SYSDATE,'YYYY') || LPAD(fd_seq.NEXTVAL,8,'0');
    END;

    PROCEDURE audit(p_action VARCHAR2, p_table VARCHAR2, p_id NUMBER, p_old VARCHAR2 DEFAULT NULL, p_new VARCHAR2 DEFAULT NULL, p_severity VARCHAR2 DEFAULT 'INFO') IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO audit_logs(log_id, session_user, action, table_name, record_id, old_value, new_value, log_date, severity)
        VALUES(log_seq.NEXTVAL, NVL(g_user,'SYSTEM'), p_action, p_table, p_id, p_old, p_new, SYSDATE, p_severity);
        COMMIT;
    END;

    PROCEDURE notify(p_customer_id NUMBER, p_type VARCHAR2, p_channel VARCHAR2, p_subject VARCHAR2, p_msg VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO notifications(notif_id, customer_id, notif_type, channel, subject, message, sent_at, status)
        VALUES(notif_seq.NEXTVAL, p_customer_id, p_type, p_channel, p_subject, p_msg, SYSDATE, 'SENT');
        COMMIT;
    END;

    PROCEDURE post_gl(p_txn_id NUMBER, p_gl_code VARCHAR2, p_dr_cr VARCHAR2, p_amount NUMBER, p_narration VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO gl_entries(gl_id, txn_id, gl_code, dr_cr, amount, entry_date, narration)
        VALUES(gl_seq.NEXTVAL, p_txn_id, p_gl_code, p_dr_cr, p_amount, SYSDATE, p_narration);
        COMMIT;
    END;

    PROCEDURE check_session IS
    BEGIN
        IF g_user IS NULL THEN
            RAISE_APPLICATION_ERROR(-20001, 'SESSION_EXPIRED: No active session. Please login.');
        END IF;
    END;

    PROCEDURE check_role(p_role VARCHAR2) IS
    BEGIN
        check_session;
        IF g_role NOT IN (
            CASE p_role
                WHEN 'TELLER'       THEN 'TELLER,ADMIN,SUPER_ADMIN'
                WHEN 'ADMIN'        THEN 'ADMIN,SUPER_ADMIN'
                WHEN 'SUPER_ADMIN'  THEN 'SUPER_ADMIN'
                WHEN 'AUDITOR'      THEN 'AUDITOR,ADMIN,SUPER_ADMIN'
                ELSE p_role
            END
        ) THEN
            IF NOT (
                (p_role = 'TELLER'      AND g_role IN ('TELLER','ADMIN','SUPER_ADMIN')) OR
                (p_role = 'ADMIN'       AND g_role IN ('ADMIN','SUPER_ADMIN'))           OR
                (p_role = 'SUPER_ADMIN' AND g_role = 'SUPER_ADMIN')                     OR
                (p_role = 'AUDITOR'     AND g_role IN ('AUDITOR','ADMIN','SUPER_ADMIN'))
            ) THEN
                audit('UNAUTHORIZED_ACCESS', 'SYSTEM', NULL, NULL, p_role, 'CRITICAL');
                RAISE_APPLICATION_ERROR(-20002, 'ACCESS_DENIED: Role ' || p_role || ' required.');
            END IF;
        END IF;
    END;

    FUNCTION get_account(p_account_id NUMBER, p_check_active BOOLEAN DEFAULT TRUE) RETURN accounts%ROWTYPE IS
        v_acc accounts%ROWTYPE;
    BEGIN
        SELECT * INTO v_acc FROM accounts WHERE account_id = p_account_id;
        IF p_check_active AND v_acc.status NOT IN ('ACTIVE') THEN
            RAISE_APPLICATION_ERROR(-20010, 'ACCOUNT_INACTIVE: Account ' || p_account_id || ' is ' || v_acc.status);
        END IF;
        RETURN v_acc;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20009, 'ACCOUNT_NOT_FOUND: Account ' || p_account_id || ' does not exist.');
    END;

    FUNCTION get_available_balance(p_account_id NUMBER) RETURN NUMBER IS
        v_bal NUMBER;
        v_hold NUMBER;
        v_lien NUMBER;
        v_od NUMBER;
    BEGIN
        SELECT a.balance, NVL(a.hold_amount,0), NVL(a.lien_amount,0), NVL(at.overdraft_limit,0)
        INTO v_bal, v_hold, v_lien, v_od
        FROM accounts a JOIN account_types at ON a.type_id = at.type_id
        WHERE a.account_id = p_account_id;
        RETURN (v_bal - v_hold - v_lien) + v_od;
    END;

    PROCEDURE record_transaction(
        p_txn_id OUT NUMBER, p_acc_id NUMBER, p_counterpart NUMBER,
        p_type VARCHAR2, p_channel VARCHAR2, p_amount NUMBER,
        p_bal_before NUMBER, p_bal_after NUMBER,
        p_desc VARCHAR2, p_ref VARCHAR2
    ) IS
        v_ref VARCHAR2(30);
    BEGIN
        v_ref := NVL(p_ref, gen_txn_ref);
        INSERT INTO transactions(
            txn_id, txn_ref, acc_id, counterpart_acc, txn_type, channel,
            amount, balance_before, balance_after, description,
            initiated_by, txn_date, value_date, status
        ) VALUES (
            txn_seq.NEXTVAL, v_ref, p_acc_id, p_counterpart, p_type, p_channel,
            p_amount, p_bal_before, p_bal_after, p_desc,
            g_user, SYSDATE, SYSDATE, 'SUCCESS'
        ) RETURNING txn_id INTO p_txn_id;
    END;

    PROCEDURE init_system IS
    BEGIN
        INSERT INTO account_types(type_id, type_code, type_name, min_balance, interest_rate, txn_limit_daily, overdraft_limit)
        VALUES(acc_type_seq.NEXTVAL,'SAVINGS','Savings Account',500,0.035,200000,0);

        INSERT INTO account_types(type_id, type_code, type_name, min_balance, interest_rate, txn_limit_daily, overdraft_limit)
        VALUES(acc_type_seq.NEXTVAL,'CURRENT','Current Account',5000,0,1000000,50000);

        INSERT INTO account_types(type_id, type_code, type_name, min_balance, interest_rate, txn_limit_daily, overdraft_limit)
        VALUES(acc_type_seq.NEXTVAL,'SALARY','Salary Account',0,0.03,500000,0);

        INSERT INTO account_types(type_id, type_code, type_name, min_balance, interest_rate, txn_limit_daily, overdraft_limit)
        VALUES(acc_type_seq.NEXTVAL,'NRI','NRI Account',10000,0.04,500000,0);

        INSERT INTO charges(charge_id, charge_code, charge_name, charge_type, amount, percentage, min_charge, max_charge)
        VALUES(charge_seq.NEXTVAL,'MIN_BAL_PENALTY','Minimum Balance Penalty','FIXED',500,NULL,NULL,NULL);

        INSERT INTO charges(charge_id, charge_code, charge_name, charge_type, amount, percentage, min_charge, max_charge)
        VALUES(charge_seq.NEXTVAL,'NEFT_CHARGE','NEFT Transaction Charge','SLAB',NULL,0.0025,10,25);

        INSERT INTO charges(charge_id, charge_code, charge_name, charge_type, amount, percentage, min_charge, max_charge)
        VALUES(charge_seq.NEXTVAL,'RTGS_CHARGE','RTGS Transaction Charge','SLAB',NULL,0.001,25,50);

        INSERT INTO fraud_rules(rule_id, rule_name, condition_type, threshold_amt, threshold_count, time_window_min, action, severity)
        VALUES(frule_seq.NEXTVAL,'HIGH_VALUE_TXN','AMOUNT_THRESHOLD',500000,NULL,NULL,'ALERT_AND_LOCK','HIGH');

        INSERT INTO fraud_rules(rule_id, rule_name, condition_type, threshold_amt, threshold_count, time_window_min, action, severity)
        VALUES(frule_seq.NEXTVAL,'RAPID_TXN','FREQUENCY_THRESHOLD',NULL,10,60,'ALERT_AND_HOLD','MEDIUM');

        INSERT INTO fraud_rules(rule_id, rule_name, condition_type, threshold_amt, threshold_count, time_window_min, action, severity)
        VALUES(frule_seq.NEXTVAL,'LARGE_WITHDRAWAL','WITHDRAWAL_THRESHOLD',200000,NULL,NULL,'ALERT_ONLY','MEDIUM');

        INSERT INTO branches(branch_id, branch_code, branch_name, city, state, ifsc)
        VALUES(branch_seq.NEXTVAL,'HO001','Head Office Branch','Mumbai','Maharashtra','BANK0HO001');

        COMMIT;
    END;

    PROCEDURE register_user(p_username VARCHAR2, p_password VARCHAR2, p_role VARCHAR2, p_branch_id NUMBER DEFAULT NULL) IS
        v_salt VARCHAR2(64);
        v_hash VARCHAR2(256);
    BEGIN
        v_salt := gen_salt;
        v_hash := hash_password(p_password, v_salt);
        INSERT INTO users(user_id, username, password_hash, salt, role, branch_id, created_at, status)
        VALUES(user_seq.NEXTVAL, LOWER(p_username), v_hash, v_salt, UPPER(p_role), p_branch_id, SYSDATE, 'ACTIVE');
        audit('REGISTER_USER','USERS', user_seq.CURRVAL, NULL, p_username);
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(-20050, 'USER_EXISTS: Username already taken.');
    END;

    PROCEDURE login(p_username VARCHAR2, p_password VARCHAR2, p_ip VARCHAR2 DEFAULT NULL) IS
        v_user      users%ROWTYPE;
        v_hash      VARCHAR2(256);
    BEGIN
        BEGIN
            SELECT * INTO v_user FROM users WHERE username = LOWER(p_username) AND status = 'ACTIVE';
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20051, 'LOGIN_FAILED: Invalid credentials.');
        END;

        IF v_user.locked_until IS NOT NULL AND v_user.locked_until > SYSDATE THEN
            RAISE_APPLICATION_ERROR(-20052, 'ACCOUNT_LOCKED: Try after ' || TO_CHAR(v_user.locked_until,'DD-MON-YYYY HH24:MI'));
        END IF;

        v_hash := hash_password(p_password, v_user.salt);

        IF v_hash != v_user.password_hash THEN
            UPDATE users SET failed_attempts = failed_attempts + 1,
                locked_until = CASE WHEN failed_attempts + 1 >= 5 THEN SYSDATE + 30/1440 ELSE NULL END
            WHERE user_id = v_user.user_id;
            audit('LOGIN_FAILED','USERS', v_user.user_id, NULL, 'Failed attempt', 'WARNING');
            RAISE_APPLICATION_ERROR(-20053, 'LOGIN_FAILED: Incorrect password. Attempts: ' || (v_user.failed_attempts + 1));
        END IF;

        UPDATE users SET failed_attempts = 0, locked_until = NULL, last_login = SYSDATE WHERE user_id = v_user.user_id;

        g_user      := v_user.username;
        g_role      := v_user.role;
        g_branch_id := v_user.branch_id;
        g_session_id := session_seq.NEXTVAL;

        INSERT INTO session_log(session_id, username, login_time, ip_address, status)
        VALUES(g_session_id, g_user, SYSDATE, p_ip, 'ACTIVE');

        audit('LOGIN','USERS', v_user.user_id, NULL, 'SUCCESS');
        DBMS_OUTPUT.PUT_LINE('LOGIN_SUCCESS | User: ' || g_user || ' | Role: ' || g_role);
    END;

    PROCEDURE logout IS
    BEGIN
        check_session;
        UPDATE session_log SET logout_time = SYSDATE, status = 'CLOSED' WHERE session_id = g_session_id;
        audit('LOGOUT','USERS', NULL, g_user, NULL);
        g_user := NULL; g_role := NULL; g_branch_id := NULL; g_session_id := NULL;
    END;

    PROCEDURE change_password(p_old_pass VARCHAR2, p_new_pass VARCHAR2) IS
        v_user  users%ROWTYPE;
        v_salt  VARCHAR2(64);
        v_hash  VARCHAR2(256);
    BEGIN
        check_session;
        SELECT * INTO v_user FROM users WHERE username = g_user;
        IF hash_password(p_old_pass, v_user.salt) != v_user.password_hash THEN
            RAISE_APPLICATION_ERROR(-20054, 'AUTH_FAILED: Current password is incorrect.');
        END IF;
        IF LENGTH(p_new_pass) < 8 THEN
            RAISE_APPLICATION_ERROR(-20055, 'WEAK_PASSWORD: Minimum 8 characters required.');
        END IF;
        v_salt := gen_salt;
        v_hash := hash_password(p_new_pass, v_salt);
        UPDATE users SET password_hash = v_hash, salt = v_salt WHERE username = g_user;
        audit('PASSWORD_CHANGE','USERS', v_user.user_id, NULL, 'Password changed');
    END;

    PROCEDURE unlock_user(p_username VARCHAR2) IS
    BEGIN
        check_role('ADMIN');
        UPDATE users SET locked_until = NULL, failed_attempts = 0 WHERE username = LOWER(p_username);
        audit('UNLOCK_USER','USERS', NULL, p_username, 'Unlocked by ' || g_user, 'WARNING');
    END;

    PROCEDURE add_customer(
        p_name VARCHAR2, p_dob DATE, p_gender VARCHAR2,
        p_pan VARCHAR2, p_aadhaar VARCHAR2, p_email VARCHAR2,
        p_phone VARCHAR2, p_address VARCHAR2, p_branch_id NUMBER
    ) IS
        v_cid   NUMBER;
        v_uid   NUMBER;
        v_salt  VARCHAR2(64);
        v_hash  VARCHAR2(256);
        v_pass  VARCHAR2(20);
    BEGIN
        check_role('TELLER');
        IF LENGTH(p_pan) != 10 THEN
            RAISE_APPLICATION_ERROR(-20060, 'INVALID_PAN: PAN must be 10 characters.');
        END IF;
        IF LENGTH(p_aadhaar) != 12 THEN
            RAISE_APPLICATION_ERROR(-20061, 'INVALID_AADHAAR: Aadhaar must be 12 digits.');
        END IF;
        v_pass := UPPER(SUBSTR(p_name,1,4)) || SUBSTR(p_dob,8,2) || '@bank';
        v_salt := gen_salt;
        v_hash := hash_password(v_pass, v_salt);
        INSERT INTO users(user_id, username, password_hash, salt, role, created_at, status)
        VALUES(user_seq.NEXTVAL, LOWER(REPLACE(p_name,' ','')) || user_seq.CURRVAL, v_hash, v_salt, 'CUSTOMER', SYSDATE, 'ACTIVE')
        RETURNING user_id INTO v_uid;

        INSERT INTO customers(customer_id, user_id, full_name, dob, gender, pan_number, aadhaar, email, phone, address, branch_id, created_at, status)
        VALUES(cust_seq.NEXTVAL, v_uid, p_name, p_dob, UPPER(p_gender), UPPER(p_pan), p_aadhaar, LOWER(p_email), p_phone, p_address, p_branch_id, SYSDATE, 'ACTIVE')
        RETURNING customer_id INTO v_cid;

        audit('ADD_CUSTOMER','CUSTOMERS', v_cid, NULL, p_name);
        notify(v_cid, 'WELCOME', 'EMAIL', 'Welcome to the Bank', 'Dear ' || p_name || ', your customer profile has been created.');
        DBMS_OUTPUT.PUT_LINE('CUSTOMER_CREATED | ID: ' || v_cid || ' | Name: ' || p_name);
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(-20062, 'DUPLICATE_CUSTOMER: PAN or Aadhaar already registered.');
    END;

    PROCEDURE update_kyc(p_customer_id NUMBER, p_status VARCHAR2) IS
    BEGIN
        check_role('ADMIN');
        IF p_status NOT IN ('VERIFIED','REJECTED','PENDING','EXPIRED') THEN
            RAISE_APPLICATION_ERROR(-20063, 'INVALID_KYC_STATUS');
        END IF;
        UPDATE customers SET kyc_status = p_status WHERE customer_id = p_customer_id;
        audit('UPDATE_KYC','CUSTOMERS', p_customer_id, NULL, p_status);
    END;

    PROCEDURE update_risk_score(p_customer_id NUMBER) IS
        v_score     NUMBER := 0;
        v_lcount    NUMBER;
        v_fcount    NUMBER;
        v_overdue   NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_lcount FROM loans WHERE customer_id = p_customer_id AND status = 'ACTIVE';
        SELECT COUNT(*) INTO v_fcount FROM fraud_alerts fa
            JOIN accounts a ON fa.acc_id = a.account_id
            WHERE a.customer_id = p_customer_id AND fa.status = 'OPEN';
        SELECT COUNT(*) INTO v_overdue FROM emi_schedule es
            JOIN loans l ON es.loan_id = l.loan_id
            WHERE l.customer_id = p_customer_id AND es.status = 'OVERDUE';
        v_score := (v_lcount * 10) + (v_fcount * 25) + (v_overdue * 15);
        UPDATE customers SET risk_score = LEAST(v_score, 100) WHERE customer_id = p_customer_id;
    END;

    PROCEDURE upgrade_segment(p_customer_id NUMBER) IS
        v_total_bal NUMBER;
        v_seg       VARCHAR2(20);
    BEGIN
        SELECT NVL(SUM(balance),0) INTO v_total_bal
        FROM accounts WHERE customer_id = p_customer_id AND status = 'ACTIVE';
        v_seg := CASE
            WHEN v_total_bal >= 10000000 THEN 'PRIORITY'
            WHEN v_total_bal >= 2000000  THEN 'PLATINUM'
            WHEN v_total_bal >= 500000   THEN 'GOLD'
            WHEN v_total_bal >= 100000   THEN 'SILVER'
            ELSE 'STANDARD'
        END;
        UPDATE customers SET segment = v_seg WHERE customer_id = p_customer_id;
    END;

    PROCEDURE open_account(p_customer_id NUMBER, p_type_code VARCHAR2, p_branch_id NUMBER DEFAULT NULL) IS
        v_type_id   NUMBER;
        v_acc_id    NUMBER;
        v_acc_no    VARCHAR2(20);
        v_branch    NUMBER;
        v_kyc       VARCHAR2(20);
    BEGIN
        check_role('TELLER');
        SELECT kyc_status INTO v_kyc FROM customers WHERE customer_id = p_customer_id;
        IF v_kyc != 'VERIFIED' THEN
            RAISE_APPLICATION_ERROR(-20070, 'KYC_REQUIRED: Customer KYC not verified.');
        END IF;
        SELECT type_id INTO v_type_id FROM account_types WHERE type_code = UPPER(p_type_code) AND ROWNUM = 1;
        v_branch := NVL(p_branch_id, g_branch_id);
        v_acc_no := gen_account_no;
        v_acc_id := acc_seq.CURRVAL;
        INSERT INTO accounts(account_id, account_no, customer_id, branch_id, type_id, balance, hold_amount, lien_amount, opened_at, last_txn, status)
        VALUES(v_acc_id, v_acc_no, p_customer_id, v_branch, v_type_id, 0, 0, 0, SYSDATE, SYSDATE, 'ACTIVE');
        audit('OPEN_ACCOUNT','ACCOUNTS', v_acc_id, NULL, 'Type: ' || p_type_code);
        notify(p_customer_id, 'ACCOUNT_OPEN', 'SMS', 'Account Opened', 'Account No: ' || v_acc_no || ' opened successfully.');
        DBMS_OUTPUT.PUT_LINE('ACCOUNT_OPENED | ID: ' || v_acc_id || ' | Account No: ' || v_acc_no);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20071, 'INVALID_ACCOUNT_TYPE: ' || p_type_code);
    END;

    PROCEDURE close_account(p_account_id NUMBER, p_reason VARCHAR2) IS
        v_acc   accounts%ROWTYPE;
    BEGIN
        check_role('ADMIN');
        v_acc := get_account(p_account_id);
        IF v_acc.balance > 0 THEN
            RAISE_APPLICATION_ERROR(-20072, 'NON_ZERO_BALANCE: Withdraw funds before closing.');
        END IF;
        IF v_acc.lien_amount > 0 THEN
            RAISE_APPLICATION_ERROR(-20073, 'LIEN_EXISTS: Release lien before closing.');
        END IF;
        UPDATE accounts SET status = 'CLOSED', closed_at = SYSDATE WHERE account_id = p_account_id;
        audit('CLOSE_ACCOUNT','ACCOUNTS', p_account_id, 'ACTIVE', 'CLOSED: ' || p_reason, 'WARNING');
    END;

    PROCEDURE lock_account(p_account_id NUMBER, p_reason VARCHAR2) IS
    BEGIN
        check_role('ADMIN');
        UPDATE accounts SET status = 'LOCKED' WHERE account_id = p_account_id;
        audit('LOCK_ACCOUNT','ACCOUNTS', p_account_id, NULL, p_reason, 'WARNING');
    END;

    PROCEDURE unlock_account(p_account_id NUMBER) IS
    BEGIN
        check_role('ADMIN');
        UPDATE accounts SET status = 'ACTIVE' WHERE account_id = p_account_id;
        audit('UNLOCK_ACCOUNT','ACCOUNTS', p_account_id, NULL, 'Unlocked by ' || g_user);
    END;

    PROCEDURE freeze_account(p_account_id NUMBER, p_reason VARCHAR2) IS
    BEGIN
        check_role('ADMIN');
        UPDATE accounts SET status = 'FROZEN' WHERE account_id = p_account_id;
        audit('FREEZE_ACCOUNT','ACCOUNTS', p_account_id, NULL, p_reason, 'CRITICAL');
    END;

    PROCEDURE mark_dormant IS
    BEGIN
        UPDATE accounts SET status = 'DORMANT'
        WHERE status = 'ACTIVE' AND last_txn < SYSDATE - 365 AND balance = 0;
        audit('MARK_DORMANT','ACCOUNTS', NULL, NULL, SQL%ROWCOUNT || ' accounts marked dormant');
    END;

    PROCEDURE place_lien(p_account_id NUMBER, p_amount NUMBER, p_reason VARCHAR2) IS
        v_acc accounts%ROWTYPE;
    BEGIN
        check_role('ADMIN');
        v_acc := get_account(p_account_id);
        IF v_acc.balance < (v_acc.lien_amount + p_amount) THEN
            RAISE_APPLICATION_ERROR(-20074, 'INSUFFICIENT_BALANCE_FOR_LIEN');
        END IF;
        UPDATE accounts SET lien_amount = lien_amount + p_amount WHERE account_id = p_account_id;
        audit('LIEN_PLACED','ACCOUNTS', p_account_id, NULL, 'Lien: ' || p_amount || ' Reason: ' || p_reason, 'WARNING');
    END;

    PROCEDURE release_lien(p_account_id NUMBER, p_amount NUMBER) IS
    BEGIN
        check_role('ADMIN');
        UPDATE accounts SET lien_amount = GREATEST(lien_amount - p_amount, 0) WHERE account_id = p_account_id;
        audit('LIEN_RELEASED','ACCOUNTS', p_account_id, NULL, 'Released: ' || p_amount);
    END;

    PROCEDURE deposit(p_account_id NUMBER, p_amount NUMBER, p_channel VARCHAR2 DEFAULT 'BRANCH', p_desc VARCHAR2 DEFAULT NULL) IS
        v_acc       accounts%ROWTYPE;
        v_txn_id    NUMBER;
        v_bal_after NUMBER;
    BEGIN
        check_session;
        IF p_amount <= 0 THEN
            RAISE_APPLICATION_ERROR(-20080, 'INVALID_AMOUNT: Amount must be positive.');
        END IF;
        IF p_amount > 2000000 THEN
            RAISE_APPLICATION_ERROR(-20081, 'LIMIT_EXCEEDED: Single deposit limit is 20,00,000.');
        END IF;
        v_acc := get_account(p_account_id);
        v_bal_after := v_acc.balance + p_amount;
        UPDATE accounts SET balance = v_bal_after, last_txn = SYSDATE WHERE account_id = p_account_id;
        record_transaction(v_txn_id, p_account_id, NULL, 'DEPOSIT', p_channel, p_amount, v_acc.balance, v_bal_after, NVL(p_desc,'Cash Deposit'), NULL);
        post_gl(v_txn_id, '1001', 'DR', p_amount, 'Cash A/c Dr');
        post_gl(v_txn_id, '2001', 'CR', p_amount, 'Customer A/c Cr');
        fraud_check(p_account_id, p_amount, 'DEPOSIT');
        notify(v_acc.customer_id, 'TXN_ALERT', 'SMS', 'Deposit Alert', 'INR ' || p_amount || ' credited. Bal: INR ' || v_bal_after);
        DBMS_OUTPUT.PUT_LINE('DEPOSIT_SUCCESS | Acc: ' || p_account_id || ' | Amt: ' || p_amount || ' | Bal: ' || v_bal_after);
    END;

    PROCEDURE withdraw(p_account_id NUMBER, p_amount NUMBER, p_channel VARCHAR2 DEFAULT 'BRANCH', p_desc VARCHAR2 DEFAULT NULL) IS
        v_acc       accounts%ROWTYPE;
        v_txn_id    NUMBER;
        v_avail     NUMBER;
        v_bal_after NUMBER;
        v_daily_txn NUMBER;
        v_daily_lim NUMBER;
    BEGIN
        check_session;
        IF p_amount <= 0 THEN
            RAISE_APPLICATION_ERROR(-20082, 'INVALID_AMOUNT: Amount must be positive.');
        END IF;
        v_acc := get_account(p_account_id);
        v_avail := get_available_balance(p_account_id);
        IF p_amount > v_avail THEN
            RAISE_APPLICATION_ERROR(-20083, 'INSUFFICIENT_BALANCE: Available: ' || v_avail);
        END IF;
        SELECT NVL(SUM(amount),0) INTO v_daily_txn
        FROM transactions
        WHERE acc_id = p_account_id AND txn_type IN ('WITHDRAWAL','TRANSFER_DR')
        AND TRUNC(txn_date) = TRUNC(SYSDATE) AND status = 'SUCCESS';
        SELECT txn_limit_daily INTO v_daily_lim FROM account_types WHERE type_id = v_acc.type_id;
        IF v_daily_txn + p_amount > v_daily_lim THEN
            RAISE_APPLICATION_ERROR(-20084, 'DAILY_LIMIT_EXCEEDED: Remaining limit: ' || (v_daily_lim - v_daily_txn));
        END IF;
        v_bal_after := v_acc.balance - p_amount;
        UPDATE accounts SET balance = v_bal_after, last_txn = SYSDATE WHERE account_id = p_account_id;
        record_transaction(v_txn_id, p_account_id, NULL, 'WITHDRAWAL', p_channel, p_amount, v_acc.balance, v_bal_after, NVL(p_desc,'Cash Withdrawal'), NULL);
        post_gl(v_txn_id, '2001', 'DR', p_amount, 'Customer A/c Dr');
        post_gl(v_txn_id, '1001', 'CR', p_amount, 'Cash A/c Cr');
        fraud_check(p_account_id, p_amount, 'WITHDRAWAL');
        notify(v_acc.customer_id, 'TXN_ALERT', 'SMS', 'Withdrawal Alert', 'INR ' || p_amount || ' debited. Bal: INR ' || v_bal_after);
        DBMS_OUTPUT.PUT_LINE('WITHDRAWAL_SUCCESS | Acc: ' || p_account_id || ' | Amt: ' || p_amount || ' | Bal: ' || v_bal_after);
    END;

    PROCEDURE transfer(p_from_acc NUMBER, p_to_acc NUMBER, p_amount NUMBER, p_channel VARCHAR2 DEFAULT 'BRANCH', p_desc VARCHAR2 DEFAULT NULL) IS
        v_from      accounts%ROWTYPE;
        v_to        accounts%ROWTYPE;
        v_txn_dr    NUMBER;
        v_txn_cr    NUMBER;
        v_ref       VARCHAR2(30);
        v_avail     NUMBER;
    BEGIN
        check_session;
        IF p_from_acc = p_to_acc THEN
            RAISE_APPLICATION_ERROR(-20085, 'SAME_ACCOUNT: Cannot transfer to same account.');
        END IF;
        IF p_amount <= 0 THEN
            RAISE_APPLICATION_ERROR(-20086, 'INVALID_AMOUNT');
        END IF;
        v_from  := get_account(p_from_acc);
        v_to    := get_account(p_to_acc);
        v_avail := get_available_balance(p_from_acc);
        IF p_amount > v_avail THEN
            RAISE_APPLICATION_ERROR(-20087, 'INSUFFICIENT_BALANCE: Available: ' || v_avail);
        END IF;
        v_ref := gen_txn_ref;
        UPDATE accounts SET balance = balance - p_amount, last_txn = SYSDATE WHERE account_id = p_from_acc;
        UPDATE accounts SET balance = balance + p_amount, last_txn = SYSDATE WHERE account_id = p_to_acc;
        record_transaction(v_txn_dr, p_from_acc, p_to_acc, 'TRANSFER_DR', p_channel, p_amount, v_from.balance, v_from.balance - p_amount, NVL(p_desc,'Fund Transfer'), v_ref);
        record_transaction(v_txn_cr, p_to_acc, p_from_acc, 'TRANSFER_CR', p_channel, p_amount, v_to.balance, v_to.balance + p_amount, NVL(p_desc,'Fund Transfer'), v_ref);
        post_gl(v_txn_dr, '2001', 'DR', p_amount, 'Transfer Dr A/c ' || p_from_acc);
        post_gl(v_txn_cr, '2001', 'CR', p_amount, 'Transfer Cr A/c ' || p_to_acc);
        fraud_check(p_from_acc, p_amount, 'TRANSFER_DR');
        notify(v_from.customer_id, 'TXN_ALERT', 'SMS', 'Transfer Alert', 'INR ' || p_amount || ' transferred to Acc ' || p_to_acc);
        notify(v_to.customer_id, 'TXN_ALERT', 'SMS', 'Credit Alert', 'INR ' || p_amount || ' received from Acc ' || p_from_acc);
        DBMS_OUTPUT.PUT_LINE('TRANSFER_SUCCESS | From: ' || p_from_acc || ' To: ' || p_to_acc || ' Amt: ' || p_amount);
    END;

    PROCEDURE reverse_transaction(p_txn_id NUMBER, p_reason VARCHAR2) IS
        v_txn   transactions%ROWTYPE;
        v_rev_id NUMBER;
    BEGIN
        check_role('ADMIN');
        SELECT * INTO v_txn FROM transactions WHERE txn_id = p_txn_id;
        IF v_txn.status = 'REVERSED' THEN
            RAISE_APPLICATION_ERROR(-20088, 'ALREADY_REVERSED');
        END IF;
        IF v_txn.txn_date < SYSDATE - 1 THEN
            RAISE_APPLICATION_ERROR(-20089, 'REVERSAL_WINDOW_EXPIRED: Can only reverse within 24 hours.');
        END IF;
        IF v_txn.txn_type = 'DEPOSIT' THEN
            withdraw(v_txn.acc_id, v_txn.amount, 'SYSTEM', 'Reversal of TXN#' || p_txn_id);
        ELSIF v_txn.txn_type = 'WITHDRAWAL' THEN
            deposit(v_txn.acc_id, v_txn.amount, 'SYSTEM', 'Reversal of TXN#' || p_txn_id);
        END IF;
        UPDATE transactions SET status = 'REVERSED' WHERE txn_id = p_txn_id;
        audit('REVERSE_TXN','TRANSACTIONS', p_txn_id, NULL, p_reason, 'WARNING');
        DBMS_OUTPUT.PUT_LINE('REVERSAL_SUCCESS | Original TXN: ' || p_txn_id);
    END;

    PROCEDURE bulk_transfer(p_from_acc NUMBER, p_amounts VARCHAR2, p_to_accounts VARCHAR2) IS
        TYPE t_num IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
        v_accs      t_num;
        v_amts      t_num;
        v_total     NUMBER := 0;
        v_avail     NUMBER;
        v_acc_str   VARCHAR2(2000) := p_to_accounts || ',';
        v_amt_str   VARCHAR2(2000) := p_amounts || ',';
        v_pos1      NUMBER;
        v_pos2      NUMBER;
        v_idx       NUMBER := 1;
    BEGIN
        check_role('TELLER');
        v_pos1 := 1;
        WHILE INSTR(v_acc_str,',',v_pos1) > 0 LOOP
            v_pos2 := INSTR(v_acc_str,',',v_pos1);
            v_accs(v_idx) := TO_NUMBER(TRIM(SUBSTR(v_acc_str, v_pos1, v_pos2 - v_pos1)));
            v_pos1 := v_pos2 + 1;
            v_idx := v_idx + 1;
        END LOOP;
        v_pos1 := 1; v_idx := 1;
        WHILE INSTR(v_amt_str,',',v_pos1) > 0 LOOP
            v_pos2 := INSTR(v_amt_str,',',v_pos1);
            v_amts(v_idx) := TO_NUMBER(TRIM(SUBSTR(v_amt_str, v_pos1, v_pos2 - v_pos1)));
            v_total := v_total + v_amts(v_idx);
            v_pos1 := v_pos2 + 1;
            v_idx := v_idx + 1;
        END LOOP;
        v_avail := get_available_balance(p_from_acc);
        IF v_total > v_avail THEN
            RAISE_APPLICATION_ERROR(-20090, 'INSUFFICIENT_BALANCE: Need ' || v_total || ' but available ' || v_avail);
        END IF;
        FOR i IN 1..v_accs.COUNT LOOP
            transfer(p_from_acc, v_accs(i), v_amts(i), 'BULK', 'Bulk Transfer');
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('BULK_TRANSFER_COMPLETE | ' || v_accs.COUNT || ' transfers | Total: ' || v_total);
    END;

    PROCEDURE apply_loan(
        p_customer_id NUMBER, p_loan_type VARCHAR2,
        p_amount NUMBER, p_rate NUMBER, p_tenure NUMBER,
        p_account_id NUMBER DEFAULT NULL, p_collateral VARCHAR2 DEFAULT NULL
    ) IS
        v_risk      NUMBER;
        v_kyc       VARCHAR2(20);
        v_lid       NUMBER;
        v_ref       VARCHAR2(20);
        v_emi       NUMBER;
    BEGIN
        check_role('TELLER');
        SELECT kyc_status, risk_score INTO v_kyc, v_risk FROM customers WHERE customer_id = p_customer_id;
        IF v_kyc != 'VERIFIED' THEN
            RAISE_APPLICATION_ERROR(-20100, 'KYC_REQUIRED');
        END IF;
        IF v_risk > 70 THEN
            RAISE_APPLICATION_ERROR(-20101, 'HIGH_RISK_CUSTOMER: Risk score ' || v_risk || ' exceeds threshold.');
        END IF;
        IF p_amount <= 0 OR p_rate <= 0 OR p_tenure <= 0 THEN
            RAISE_APPLICATION_ERROR(-20102, 'INVALID_LOAN_PARAMS');
        END IF;
        v_ref := gen_loan_ref;
        v_emi := ROUND((p_amount * (p_rate/1200) * POWER(1 + p_rate/1200, p_tenure)) / (POWER(1 + p_rate/1200, p_tenure) - 1), 2);
        INSERT INTO loans(loan_id, loan_ref, customer_id, account_id, loan_type, principal, outstanding, interest_rate, tenure_months, emi_amount, collateral, status)
        VALUES(loan_seq.NEXTVAL, v_ref, p_customer_id, p_account_id, UPPER(p_loan_type), p_amount, p_amount, p_rate, p_tenure, v_emi, p_collateral, 'PENDING')
        RETURNING loan_id INTO v_lid;
        audit('APPLY_LOAN','LOANS', v_lid, NULL, 'Type: ' || p_loan_type || ' Amt: ' || p_amount);
        notify(p_customer_id,'LOAN_UPDATE','EMAIL','Loan Application','Loan Ref: ' || v_ref || ' applied for INR ' || p_amount || '. EMI: INR ' || v_emi);
        DBMS_OUTPUT.PUT_LINE('LOAN_APPLIED | Ref: ' || v_ref || ' | EMI: ' || v_emi || ' | Loan ID: ' || v_lid);
    END;

    PROCEDURE approve_loan(p_loan_id NUMBER) IS
    BEGIN
        check_role('ADMIN');
        UPDATE loans SET status = 'APPROVED', approved_by = g_user WHERE loan_id = p_loan_id AND status = 'PENDING';
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20103, 'LOAN_NOT_FOUND_OR_NOT_PENDING');
        END IF;
        audit('APPROVE_LOAN','LOANS', p_loan_id, 'PENDING', 'APPROVED by ' || g_user);
    END;

    PROCEDURE disburse_loan(p_loan_id NUMBER) IS
        v_loan  loans%ROWTYPE;
        v_txn   NUMBER;
    BEGIN
        check_role('ADMIN');
        SELECT * INTO v_loan FROM loans WHERE loan_id = p_loan_id AND status = 'APPROVED';
        IF v_loan.account_id IS NOT NULL THEN
            deposit(v_loan.account_id, v_loan.principal, 'SYSTEM', 'Loan Disbursement - ' || v_loan.loan_ref);
        END IF;
        UPDATE loans SET status = 'ACTIVE', disbursed_at = SYSDATE, maturity_date = ADD_MONTHS(SYSDATE, v_loan.tenure_months)
        WHERE loan_id = p_loan_id;
        audit('DISBURSE_LOAN','LOANS', p_loan_id, 'APPROVED', 'DISBURSED');
        generate_emi_schedule(p_loan_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20104, 'LOAN_NOT_APPROVED');
    END;

    PROCEDURE generate_emi_schedule(p_loan_id NUMBER) IS
        v_loan          loans%ROWTYPE;
        v_balance       NUMBER;
        v_monthly_rate  NUMBER;
        v_principal_c   NUMBER;
        v_interest_c    NUMBER;
    BEGIN
        SELECT * INTO v_loan FROM loans WHERE loan_id = p_loan_id;
        v_balance       := v_loan.principal;
        v_monthly_rate  := v_loan.interest_rate / 1200;
        FOR i IN 1..v_loan.tenure_months LOOP
            v_interest_c    := ROUND(v_balance * v_monthly_rate, 2);
            v_principal_c   := ROUND(v_loan.emi_amount - v_interest_c, 2);
            v_balance       := v_balance - v_principal_c;
            INSERT INTO emi_schedule(emi_id, loan_id, emi_number, due_date, principal_comp, interest_comp, emi_amount, status)
            VALUES(emi_seq.NEXTVAL, p_loan_id, i, ADD_MONTHS(NVL(v_loan.disbursed_at,SYSDATE), i), v_principal_c, v_interest_c, v_loan.emi_amount, 'PENDING');
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('EMI_SCHEDULE_GENERATED | Loan: ' || p_loan_id || ' | EMIs: ' || v_loan.tenure_months);
    END;

    PROCEDURE pay_emi(p_loan_id NUMBER, p_amount NUMBER, p_account_id NUMBER DEFAULT NULL) IS
        v_emi       emi_schedule%ROWTYPE;
        v_loan      loans%ROWTYPE;
        v_penalty   NUMBER := 0;
    BEGIN
        check_session;
        SELECT * INTO v_loan FROM loans WHERE loan_id = p_loan_id AND status = 'ACTIVE';
        SELECT * INTO v_emi FROM emi_schedule
        WHERE loan_id = p_loan_id AND status IN ('PENDING','OVERDUE','PARTIAL')
        ORDER BY emi_number FETCH FIRST 1 ROW ONLY;

        IF v_emi.due_date < SYSDATE - 1 THEN
            v_penalty := ROUND(v_emi.emi_amount * 0.02, 2);
        END IF;

        IF p_account_id IS NOT NULL THEN
            withdraw(p_account_id, p_amount + v_penalty, 'SYSTEM', 'EMI Payment Loan#' || p_loan_id);
        END IF;

        UPDATE emi_schedule SET paid_amount = p_amount, paid_date = SYSDATE, penalty = v_penalty,
            status = CASE WHEN p_amount >= emi_amount THEN 'PAID' ELSE 'PARTIAL' END
        WHERE emi_id = v_emi.emi_id;

        UPDATE loans SET outstanding = outstanding - p_amount,
            status = CASE WHEN outstanding - p_amount <= 0 THEN 'CLOSED' ELSE 'ACTIVE' END
        WHERE loan_id = p_loan_id;

        audit('PAY_EMI','LOANS', p_loan_id, NULL, 'Paid: ' || p_amount || ' Penalty: ' || v_penalty);
        DBMS_OUTPUT.PUT_LINE('EMI_PAID | Loan: ' || p_loan_id || ' | Paid: ' || p_amount || ' | Penalty: ' || v_penalty);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20110, 'NO_PENDING_EMI_FOUND');
    END;

    PROCEDURE process_overdue_emis IS
        v_count NUMBER := 0;
    BEGIN
        FOR e IN (
            SELECT es.emi_id, l.customer_id
            FROM emi_schedule es JOIN loans l ON es.loan_id = l.loan_id
            WHERE es.status = 'PENDING' AND es.due_date < SYSDATE AND l.status = 'ACTIVE'
        ) LOOP
            UPDATE emi_schedule SET status = 'OVERDUE' WHERE emi_id = e.emi_id;
            notify(e.customer_id, 'EMI_OVERDUE', 'SMS', 'EMI Overdue', 'Your EMI is overdue. Pay immediately to avoid penalty.');
            v_count := v_count + 1;
        END LOOP;
        UPDATE customers c SET risk_score = LEAST(risk_score + 15, 100)
        WHERE customer_id IN (
            SELECT DISTINCT l.customer_id FROM emi_schedule es JOIN loans l ON es.loan_id = l.loan_id
            WHERE es.status = 'OVERDUE'
        );
        audit('OVERDUE_PROCESS','EMI_SCHEDULE', NULL, NULL, v_count || ' EMIs marked overdue');
        DBMS_OUTPUT.PUT_LINE('OVERDUE_PROCESSING | Marked: ' || v_count || ' EMIs');
    END;

    PROCEDURE foreclose_loan(p_loan_id NUMBER, p_account_id NUMBER) IS
        v_loan  loans%ROWTYPE;
        v_fore  NUMBER;
    BEGIN
        check_role('ADMIN');
        SELECT * INTO v_loan FROM loans WHERE loan_id = p_loan_id AND status = 'ACTIVE';
        v_fore := ROUND(v_loan.outstanding * 1.02, 2);
        withdraw(p_account_id, v_fore, 'SYSTEM', 'Loan Foreclosure - ' || v_loan.loan_ref);
        UPDATE loans SET outstanding = 0, status = 'FORECLOSED' WHERE loan_id = p_loan_id;
        UPDATE emi_schedule SET status = 'WAIVED' WHERE loan_id = p_loan_id AND status IN ('PENDING','OVERDUE');
        audit('FORECLOSE_LOAN','LOANS', p_loan_id, NULL, 'Foreclosed. Amount: ' || v_fore, 'WARNING');
        DBMS_OUTPUT.PUT_LINE('LOAN_FORECLOSED | Loan: ' || p_loan_id || ' | Closure Amt: ' || v_fore);
    END;

    PROCEDURE open_fd(p_customer_id NUMBER, p_account_id NUMBER, p_amount NUMBER, p_tenure_days NUMBER, p_auto_renew VARCHAR2 DEFAULT 'N') IS
        v_rate      NUMBER;
        v_mat_amt   NUMBER;
        v_fd_id     NUMBER;
        v_ref       VARCHAR2(20);
    BEGIN
        check_role('TELLER');
        IF p_amount < 10000 THEN
            RAISE_APPLICATION_ERROR(-20120, 'MIN_FD_AMOUNT: Minimum FD amount is 10,000.');
        END IF;
        SELECT rate INTO v_rate FROM interest_rates
        WHERE product_type = 'FD' AND status = 'ACTIVE'
        AND p_amount BETWEEN NVL(tier_from,0) AND NVL(tier_to, 999999999)
        AND effective_from <= SYSDATE AND NVL(effective_to, SYSDATE+1) > SYSDATE
        AND ROWNUM = 1;
        v_mat_amt := ROUND(p_amount * POWER(1 + v_rate/365, p_tenure_days), 2);
        v_ref := gen_fd_ref;
        INSERT INTO fixed_deposits(fd_id, fd_ref, customer_id, account_id, principal, rate, tenure_days, maturity_amount, maturity_date, auto_renew, status)
        VALUES(fd_seq.NEXTVAL, v_ref, p_customer_id, p_account_id, p_amount, v_rate, p_tenure_days, v_mat_amt, SYSDATE + p_tenure_days, p_auto_renew, 'ACTIVE')
        RETURNING fd_id INTO v_fd_id;
        withdraw(p_account_id, p_amount, 'SYSTEM', 'FD Creation - ' || v_ref);
        audit('OPEN_FD','FIXED_DEPOSITS', v_fd_id, NULL, 'Amt: ' || p_amount || ' Rate: ' || v_rate || ' Days: ' || p_tenure_days);
        DBMS_OUTPUT.PUT_LINE('FD_OPENED | Ref: ' || v_ref || ' | Maturity: ' || v_mat_amt);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20121, 'FD_RATE_NOT_FOUND: No applicable interest rate defined.');
    END;

    PROCEDURE close_fd(p_fd_id NUMBER, p_premature VARCHAR2 DEFAULT 'N') IS
        v_fd    fixed_deposits%ROWTYPE;
        v_payout NUMBER;
        v_rate  NUMBER;
    BEGIN
        check_role('TELLER');
        SELECT * INTO v_fd FROM fixed_deposits WHERE fd_id = p_fd_id AND status = 'ACTIVE';
        IF p_premature = 'Y' THEN
            v_rate  := v_fd.rate * 0.5;
            v_payout := ROUND(v_fd.principal * POWER(1 + v_rate/365, SYSDATE - v_fd.opened_at), 2);
        ELSIF v_fd.auto_renew = 'Y' THEN
            open_fd(v_fd.customer_id, v_fd.account_id, v_fd.maturity_amount, v_fd.tenure_days, 'Y');
            v_payout := 0;
        ELSE
            v_payout := v_fd.maturity_amount;
        END IF;
        IF v_payout > 0 THEN
            deposit(v_fd.account_id, v_payout, 'SYSTEM', 'FD Maturity/Closure - ' || v_fd.fd_ref);
        END IF;
        UPDATE fixed_deposits SET status = CASE WHEN p_premature='Y' THEN 'PREMATURELY_CLOSED' ELSE 'MATURED' END WHERE fd_id = p_fd_id;
        audit('CLOSE_FD','FIXED_DEPOSITS', p_fd_id, NULL, 'Payout: ' || v_payout);
        DBMS_OUTPUT.PUT_LINE('FD_CLOSED | ID: ' || p_fd_id || ' | Payout: ' || v_payout);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20122, 'FD_NOT_FOUND');
    END;

    PROCEDURE process_fd_maturity IS
        v_count NUMBER := 0;
    BEGIN
        FOR fd IN (SELECT fd_id FROM fixed_deposits WHERE status = 'ACTIVE' AND maturity_date <= SYSDATE) LOOP
            close_fd(fd.fd_id, 'N');
            v_count := v_count + 1;
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('FD_MATURITY_PROCESSED | Count: ' || v_count);
    END;

    PROCEDURE issue_card(p_customer_id NUMBER, p_account_id NUMBER, p_card_type VARCHAR2, p_credit_limit NUMBER DEFAULT NULL) IS
        v_card_no   VARCHAR2(20);
        v_card_id   NUMBER;
        v_exp       DATE;
    BEGIN
        check_role('TELLER');
        v_card_no   := LPAD(card_seq.NEXTVAL,16,'4');
        v_exp       := ADD_MONTHS(SYSDATE, 60);
        INSERT INTO cards(card_id, card_no, card_type, account_id, customer_id, credit_limit, available_limit, expiry_date, issued_at, status)
        VALUES(card_seq.CURRVAL, v_card_no, UPPER(p_card_type), p_account_id, p_customer_id,
               p_credit_limit, p_credit_limit, v_exp, SYSDATE, 'ACTIVE')
        RETURNING card_id INTO v_card_id;
        audit('ISSUE_CARD','CARDS', v_card_id, NULL, 'Type: ' || p_card_type || ' Exp: ' || TO_CHAR(v_exp,'MM/YY'));
        DBMS_OUTPUT.PUT_LINE('CARD_ISSUED | No: ****' || SUBSTR(v_card_no,-4) || ' | Exp: ' || TO_CHAR(v_exp,'MM/YY'));
    END;

    PROCEDURE block_card(p_card_id NUMBER, p_reason VARCHAR2) IS
    BEGIN
        check_role('TELLER');
        UPDATE cards SET status = 'BLOCKED' WHERE card_id = p_card_id;
        audit('BLOCK_CARD','CARDS', p_card_id, NULL, p_reason, 'WARNING');
    END;

    PROCEDURE card_transaction(p_card_id NUMBER, p_merchant VARCHAR2, p_amount NUMBER, p_currency VARCHAR2 DEFAULT 'INR') IS
        v_card  cards%ROWTYPE;
        v_auth  VARCHAR2(20);
    BEGIN
        check_session;
        SELECT * INTO v_card FROM cards WHERE card_id = p_card_id AND status = 'ACTIVE';
        IF v_card.expiry_date < SYSDATE THEN
            RAISE_APPLICATION_ERROR(-20130, 'CARD_EXPIRED');
        END IF;
        IF v_card.card_type = 'CREDIT' THEN
            IF p_amount > v_card.available_limit THEN
                RAISE_APPLICATION_ERROR(-20131, 'CREDIT_LIMIT_EXCEEDED: Available ' || v_card.available_limit);
            END IF;
            UPDATE cards SET available_limit = available_limit - p_amount WHERE card_id = p_card_id;
        ELSE
            withdraw(v_card.account_id, p_amount, 'CARD', 'Card Txn: ' || p_merchant);
        END IF;
        v_auth := UPPER(RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(3)));
        INSERT INTO card_transactions(card_txn_id, card_id, merchant_name, amount, currency, txn_date, auth_code, channel, status)
        VALUES(card_txn_seq.NEXTVAL, p_card_id, p_merchant, p_amount, p_currency, SYSDATE, v_auth, 'POS', 'APPROVED');
        DBMS_OUTPUT.PUT_LINE('CARD_TXN_APPROVED | Auth: ' || v_auth || ' | Merchant: ' || p_merchant || ' | Amt: ' || p_amount);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20132, 'CARD_NOT_ACTIVE');
    END;

    PROCEDURE add_beneficiary(p_customer_id NUMBER, p_name VARCHAR2, p_acc_no VARCHAR2, p_ifsc VARCHAR2, p_bank VARCHAR2) IS
    BEGIN
        check_session;
        INSERT INTO beneficiaries(beneficiary_id, customer_id, ben_name, ben_account_no, ben_ifsc, bank_name, added_at, status)
        VALUES(ben_seq.NEXTVAL, p_customer_id, p_name, p_acc_no, p_ifsc, p_bank, SYSDATE, 'ACTIVE');
        audit('ADD_BENEFICIARY','BENEFICIARIES', ben_seq.CURRVAL, NULL, p_name);
    END;

    PROCEDURE setup_standing_instruction(p_from_acc NUMBER, p_to_acc NUMBER, p_amount NUMBER, p_frequency VARCHAR2, p_start_date DATE, p_end_date DATE) IS
    BEGIN
        check_session;
        INSERT INTO standing_instructions(si_id, from_acc, to_acc, amount, frequency, next_run, end_date, status)
        VALUES(si_seq.NEXTVAL, p_from_acc, p_to_acc, p_amount, UPPER(p_frequency), p_start_date, p_end_date, 'ACTIVE');
        audit('SETUP_SI','STANDING_INSTRUCTIONS', si_seq.CURRVAL, NULL, 'Freq: ' || p_frequency || ' Amt: ' || p_amount);
    END;

    PROCEDURE process_standing_instructions IS
        v_count NUMBER := 0;
    BEGIN
        FOR si IN (
            SELECT * FROM standing_instructions
            WHERE status = 'ACTIVE' AND next_run <= SYSDATE AND NVL(end_date, SYSDATE+1) > SYSDATE
        ) LOOP
            BEGIN
                transfer(si.from_acc, si.to_acc, si.amount, 'SI', 'Standing Instruction SI#' || si.si_id);
                UPDATE standing_instructions SET next_run =
                    CASE si.frequency
                        WHEN 'DAILY'     THEN si.next_run + 1
                        WHEN 'WEEKLY'    THEN si.next_run + 7
                        WHEN 'MONTHLY'   THEN ADD_MONTHS(si.next_run, 1)
                        WHEN 'QUARTERLY' THEN ADD_MONTHS(si.next_run, 3)
                        WHEN 'YEARLY'    THEN ADD_MONTHS(si.next_run, 12)
                    END
                WHERE si_id = si.si_id;
                v_count := v_count + 1;
            EXCEPTION
                WHEN OTHERS THEN
                    UPDATE standing_instructions SET status = 'FAILED' WHERE si_id = si.si_id;
                    audit('SI_FAILED','STANDING_INSTRUCTIONS', si.si_id, NULL, SQLERRM, 'WARNING');
            END;
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('SI_PROCESSED | Count: ' || v_count);
    END;

    PROCEDURE apply_daily_interest IS
        v_count NUMBER := 0;
    BEGIN
        FOR a IN (
            SELECT a.account_id, a.balance, at.interest_rate
            FROM accounts a JOIN account_types at ON a.type_id = at.type_id
            WHERE a.status = 'ACTIVE' AND at.interest_rate > 0 AND a.balance > 0
        ) LOOP
            DECLARE
                v_interest  NUMBER;
                v_txn_id    NUMBER;
                v_new_bal   NUMBER;
            BEGIN
                v_interest  := ROUND(a.balance * a.interest_rate / 365, 2);
                v_new_bal   := a.balance + v_interest;
                UPDATE accounts SET balance = v_new_bal WHERE account_id = a.account_id;
                record_transaction(v_txn_id, a.account_id, NULL, 'INTEREST_CREDIT', 'SYSTEM', v_interest, a.balance, v_new_bal, 'Daily Interest Credit', NULL);
                v_count := v_count + 1;
            END;
        END LOOP;
        audit('APPLY_INTEREST','ACCOUNTS', NULL, NULL, v_count || ' accounts credited');
        DBMS_OUTPUT.PUT_LINE('INTEREST_APPLIED | Accounts: ' || v_count);
    END;

    PROCEDURE apply_charges(p_account_id NUMBER, p_charge_code VARCHAR2) IS
        v_charge    charges%ROWTYPE;
        v_acc       accounts%ROWTYPE;
        v_amt       NUMBER;
        v_txn_id    NUMBER;
    BEGIN
        check_role('TELLER');
        SELECT * INTO v_charge FROM charges WHERE charge_code = p_charge_code AND status = 'ACTIVE';
        v_acc := get_account(p_account_id);
        IF v_charge.charge_type = 'FIXED' THEN
            v_amt := v_charge.amount;
        ELSIF v_charge.charge_type = 'SLAB' THEN
            v_amt := GREATEST(NVL(v_charge.min_charge,0), LEAST(v_acc.balance * v_charge.percentage, NVL(v_charge.max_charge, 999999)));
        END IF;
        v_amt := ROUND(v_amt * (1 + NVL(v_charge.gst_rate,0)), 2);
        UPDATE accounts SET balance = balance - v_amt WHERE account_id = p_account_id;
        record_transaction(v_txn_id, p_account_id, NULL, 'FEE_DEBIT', 'SYSTEM', v_amt, v_acc.balance, v_acc.balance - v_amt, 'Charge: ' || v_charge.charge_name, NULL);
        audit('APPLY_CHARGE','ACCOUNTS', p_account_id, NULL, 'Code: ' || p_charge_code || ' Amt: ' || v_amt);
        DBMS_OUTPUT.PUT_LINE('CHARGE_APPLIED | Code: ' || p_charge_code || ' | Amount: ' || v_amt);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20140, 'CHARGE_NOT_FOUND: ' || p_charge_code);
    END;

    PROCEDURE apply_min_balance_penalty IS
        v_count NUMBER := 0;
    BEGIN
        FOR a IN (
            SELECT a.account_id, a.balance, a.customer_id, at.min_balance
            FROM accounts a JOIN account_types at ON a.type_id = at.type_id
            WHERE a.status = 'ACTIVE' AND a.balance < at.min_balance AND at.min_balance > 0
        ) LOOP
            BEGIN
                apply_charges(a.account_id, 'MIN_BAL_PENALTY');
                notify(a.customer_id,'PENALTY_ALERT','SMS','Minimum Balance Penalty','Penalty charged for non-maintenance of minimum balance.');
                v_count := v_count + 1;
            EXCEPTION WHEN OTHERS THEN NULL;
            END;
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('MIN_BAL_PENALTY | Applied to: ' || v_count || ' accounts');
    END;

    PROCEDURE fraud_check(p_acc_id NUMBER, p_amount NUMBER, p_txn_type VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        v_count     NUMBER;
        v_rule      fraud_rules%ROWTYPE;
        v_alert_id  NUMBER;
        v_score     NUMBER := 0;
        v_action    VARCHAR2(50);
    BEGIN
        FOR r IN (SELECT * FROM fraud_rules WHERE status = 'ACTIVE') LOOP
            v_action := NULL;
            IF r.condition_type = 'AMOUNT_THRESHOLD' AND p_amount >= r.threshold_amt THEN
                v_score := v_score + 40;
                v_action := r.action;
            ELSIF r.condition_type = 'WITHDRAWAL_THRESHOLD' AND p_txn_type IN ('WITHDRAWAL','TRANSFER_DR') AND p_amount >= r.threshold_amt THEN
                v_score := v_score + 25;
                v_action := r.action;
            ELSIF r.condition_type = 'FREQUENCY_THRESHOLD' THEN
                SELECT COUNT(*) INTO v_count FROM transactions
                WHERE acc_id = p_acc_id AND txn_date >= SYSDATE - r.time_window_min/1440 AND status = 'SUCCESS';
                IF v_count >= r.threshold_count THEN
                    v_score := v_score + 35;
                    v_action := r.action;
                END IF;
            END IF;
            IF v_action IS NOT NULL THEN
                INSERT INTO fraud_alerts(alert_id, rule_id, acc_id, alert_type, amount, risk_score, reason, action_taken, alert_date, status)
                VALUES(alert_seq.NEXTVAL, r.rule_id, p_acc_id, r.condition_type, p_amount, v_score,
                       'Rule: ' || r.rule_name || ' | Type: ' || p_txn_type, v_action, SYSDATE, 'OPEN')
                RETURNING alert_id INTO v_alert_id;
                IF v_action = 'ALERT_AND_LOCK' THEN
                    UPDATE accounts SET status = 'LOCKED' WHERE account_id = p_acc_id;
                ELSIF v_action = 'ALERT_AND_HOLD' THEN
                    UPDATE accounts SET hold_amount = hold_amount + p_amount WHERE account_id = p_acc_id;
                END IF;
                INSERT INTO audit_logs(log_id, session_user, action, table_name, record_id, new_value, log_date, severity)
                VALUES(log_seq.NEXTVAL, NVL(g_user,'SYSTEM'), 'FRAUD_ALERT', 'ACCOUNTS', p_acc_id,
                       'Alert#' || v_alert_id || ' Score:' || v_score, SYSDATE, 'CRITICAL');
            END IF;
        END LOOP;
        COMMIT;
    END;

    PROCEDURE review_fraud_alert(p_alert_id NUMBER, p_action VARCHAR2, p_reviewer VARCHAR2) IS
    BEGIN
        check_role('ADMIN');
        UPDATE fraud_alerts SET status = p_action, reviewed_by = p_reviewer WHERE alert_id = p_alert_id;
        IF p_action = 'CLEARED' THEN
            UPDATE accounts SET status = 'ACTIVE', hold_amount = 0
            WHERE account_id = (SELECT acc_id FROM fraud_alerts WHERE alert_id = p_alert_id);
        END IF;
        audit('REVIEW_FRAUD','FRAUD_ALERTS', p_alert_id, 'OPEN', p_action || ' by ' || p_reviewer, 'WARNING');
    END;

    PROCEDURE mini_statement(p_account_id NUMBER, p_rows NUMBER DEFAULT 10) IS
        v_acc   accounts%ROWTYPE;
        v_bal   NUMBER;
    BEGIN
        check_session;
        v_acc := get_account(p_account_id, FALSE);
        DBMS_OUTPUT.PUT_LINE('=== MINI STATEMENT | Account: ' || p_account_id || ' ===');
        DBMS_OUTPUT.PUT_LINE(RPAD('DATE',22) || RPAD('TYPE',15) || RPAD('AMOUNT',14) || RPAD('BALANCE',14) || 'DESC');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',75,'-'));
        FOR r IN (
            SELECT * FROM transactions WHERE acc_id = p_account_id
            ORDER BY txn_date DESC FETCH FIRST p_rows ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(TO_CHAR(r.txn_date,'DD-MON-YY HH24:MI'),22) ||
                RPAD(r.txn_type,15) ||
                RPAD(TO_CHAR(r.amount,'99,99,999.99'),14) ||
                RPAD(TO_CHAR(r.balance_after,'99,99,999.99'),14) ||
                NVL(SUBSTR(r.description,1,20),'')
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE(RPAD('-',75,'-'));
        DBMS_OUTPUT.PUT_LINE('Current Balance: ' || v_acc.balance || ' | Status: ' || v_acc.status);
    END;

    PROCEDURE account_summary(p_customer_id NUMBER) IS
        v_cust  customers%ROWTYPE;
    BEGIN
        check_session;
        SELECT * INTO v_cust FROM customers WHERE customer_id = p_customer_id;
        DBMS_OUTPUT.PUT_LINE('=== ACCOUNT SUMMARY | Customer: ' || v_cust.full_name || ' ===');
        DBMS_OUTPUT.PUT_LINE('KYC: ' || v_cust.kyc_status || ' | Segment: ' || v_cust.segment || ' | Risk Score: ' || v_cust.risk_score);
        DBMS_OUTPUT.PUT_LINE(RPAD('-',70,'-'));
        DBMS_OUTPUT.PUT_LINE(RPAD('ACC ID',10) || RPAD('ACCOUNT NO',15) || RPAD('TYPE',12) || RPAD('BALANCE',15) || 'STATUS');
        FOR a IN (
            SELECT a.account_id, a.account_no, at.type_code, a.balance, a.status
            FROM accounts a JOIN account_types at ON a.type_id = at.type_id
            WHERE a.customer_id = p_customer_id
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(a.account_id,10) || RPAD(a.account_no,15) ||
                RPAD(a.type_code,12) || RPAD(TO_CHAR(a.balance,'99,99,999.99'),15) || a.status
            );
        END LOOP;
    END;

    PROCEDURE loan_statement(p_loan_id NUMBER) IS
        v_loan  loans%ROWTYPE;
        v_paid  NUMBER;
    BEGIN
        check_session;
        SELECT * INTO v_loan FROM loans WHERE loan_id = p_loan_id;
        SELECT NVL(SUM(paid_amount),0) INTO v_paid FROM emi_schedule WHERE loan_id = p_loan_id AND status = 'PAID';
        DBMS_OUTPUT.PUT_LINE('=== LOAN STATEMENT | Ref: ' || v_loan.loan_ref || ' ===');
        DBMS_OUTPUT.PUT_LINE('Type: ' || v_loan.loan_type || ' | Principal: ' || v_loan.principal || ' | Rate: ' || v_loan.interest_rate || '%');
        DBMS_OUTPUT.PUT_LINE('Outstanding: ' || v_loan.outstanding || ' | EMI: ' || v_loan.emi_amount || ' | Total Paid: ' || v_paid);
        DBMS_OUTPUT.PUT_LINE(RPAD('-',70,'-'));
        DBMS_OUTPUT.PUT_LINE(RPAD('EMI#',6)||RPAD('DUE DATE',14)||RPAD('EMI AMT',12)||RPAD('PRINCIPAL',12)||RPAD('INTEREST',12)||'STATUS');
        FOR e IN (SELECT * FROM emi_schedule WHERE loan_id = p_loan_id ORDER BY emi_number) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(e.emi_number,6) || RPAD(TO_CHAR(e.due_date,'DD-MON-YY'),14) ||
                RPAD(e.emi_amount,12) || RPAD(e.principal_comp,12) || RPAD(e.interest_comp,12) || e.status
            );
        END LOOP;
    END;

    PROCEDURE fd_summary(p_customer_id NUMBER) IS
    BEGIN
        check_session;
        DBMS_OUTPUT.PUT_LINE('=== FD SUMMARY | Customer: ' || p_customer_id || ' ===');
        DBMS_OUTPUT.PUT_LINE(RPAD('FD REF',15)||RPAD('PRINCIPAL',14)||RPAD('RATE',8)||RPAD('MATURITY DATE',16)||RPAD('MATURITY AMT',14)||'STATUS');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',75,'-'));
        FOR f IN (SELECT * FROM fixed_deposits WHERE customer_id = p_customer_id ORDER BY opened_at) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(f.fd_ref,15) || RPAD(f.principal,14) || RPAD(f.rate,8) ||
                RPAD(TO_CHAR(f.maturity_date,'DD-MON-YY'),16) || RPAD(f.maturity_amount,14) || f.status
            );
        END LOOP;
    END;

    PROCEDURE generate_ledger_report(p_from_date DATE, p_to_date DATE) IS
        v_total_dr  NUMBER := 0;
        v_total_cr  NUMBER := 0;
    BEGIN
        check_role('AUDITOR');
        DBMS_OUTPUT.PUT_LINE('=== GENERAL LEDGER REPORT | ' || TO_CHAR(p_from_date,'DD-MON-YYYY') || ' to ' || TO_CHAR(p_to_date,'DD-MON-YYYY') || ' ===');
        DBMS_OUTPUT.PUT_LINE(RPAD('GL CODE',12)||RPAD('DR/CR',6)||RPAD('AMOUNT',16)||'NARRATION');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',65,'-'));
        FOR g IN (
            SELECT gl.gl_code, gl.dr_cr, SUM(gl.amount) total, MAX(gl.narration) narr
            FROM gl_entries gl JOIN transactions t ON gl.txn_id = t.txn_id
            WHERE t.txn_date BETWEEN p_from_date AND p_to_date + 1
            GROUP BY gl.gl_code, gl.dr_cr ORDER BY gl.gl_code, gl.dr_cr
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(g.gl_code,12)||RPAD(g.dr_cr,6)||RPAD(TO_CHAR(g.total,'9,99,99,999.99'),16)||g.narr);
            IF g.dr_cr = 'DR' THEN v_total_dr := v_total_dr + g.total;
            ELSE v_total_cr := v_total_cr + g.total; END IF;
        END LOOP;
        DBMS_OUTPUT.PUT_LINE(RPAD('-',65,'-'));
        DBMS_OUTPUT.PUT_LINE('TOTAL DEBITS : ' || TO_CHAR(v_total_dr,'9,99,99,999.99'));
        DBMS_OUTPUT.PUT_LINE('TOTAL CREDITS: ' || TO_CHAR(v_total_cr,'9,99,99,999.99'));
        DBMS_OUTPUT.PUT_LINE('DIFFERENCE   : ' || TO_CHAR(v_total_dr - v_total_cr,'9,99,99,999.99'));
    END;

    PROCEDURE customer_360(p_customer_id NUMBER) IS
        v_cust  customers%ROWTYPE;
        v_acc_c NUMBER; v_loan_c NUMBER; v_fd_c NUMBER; v_card_c NUMBER; v_alert_c NUMBER;
        v_tot_bal NUMBER;
    BEGIN
        check_role('AUDITOR');
        SELECT * INTO v_cust FROM customers WHERE customer_id = p_customer_id;
        SELECT COUNT(*), NVL(SUM(balance),0) INTO v_acc_c, v_tot_bal FROM accounts WHERE customer_id = p_customer_id AND status = 'ACTIVE';
        SELECT COUNT(*) INTO v_loan_c FROM loans WHERE customer_id = p_customer_id AND status = 'ACTIVE';
        SELECT COUNT(*) INTO v_fd_c FROM fixed_deposits WHERE customer_id = p_customer_id AND status = 'ACTIVE';
        SELECT COUNT(*) INTO v_card_c FROM cards WHERE customer_id = p_customer_id AND status = 'ACTIVE';
        SELECT COUNT(*) INTO v_alert_c FROM fraud_alerts fa JOIN accounts a ON fa.acc_id = a.account_id WHERE a.customer_id = p_customer_id AND fa.status = 'OPEN';
        DBMS_OUTPUT.PUT_LINE('=== CUSTOMER 360 VIEW ===');
        DBMS_OUTPUT.PUT_LINE('Name     : ' || v_cust.full_name);
        DBMS_OUTPUT.PUT_LINE('CIF ID   : ' || p_customer_id || ' | PAN: ' || v_cust.pan_number);
        DBMS_OUTPUT.PUT_LINE('KYC      : ' || v_cust.kyc_status || ' | Segment: ' || v_cust.segment || ' | Risk: ' || v_cust.risk_score);
        DBMS_OUTPUT.PUT_LINE('Accounts : ' || v_acc_c || ' | Total Balance: ' || TO_CHAR(v_tot_bal,'9,99,99,999.99'));
        DBMS_OUTPUT.PUT_LINE('Loans    : ' || v_loan_c || ' Active');
        DBMS_OUTPUT.PUT_LINE('FDs      : ' || v_fd_c || ' Active');
        DBMS_OUTPUT.PUT_LINE('Cards    : ' || v_card_c || ' Active');
        DBMS_OUTPUT.PUT_LINE('Fraud Alerts (Open): ' || v_alert_c);
    END;

END bank_core;
/

BEGIN
    bank_core.init_system;
END;
/

BEGIN
    bank_core.register_user('superadmin', 'Admin@12345', 'SUPER_ADMIN', 1);
    bank_core.register_user('admin01', 'Admin@12345', 'ADMIN', 1);
    bank_core.register_user('teller01', 'Teller@123', 'TELLER', 1);
    bank_core.register_user('auditor01', 'Audit@123', 'AUDITOR', 1);
END;
/

BEGIN
    INSERT INTO interest_rates(rate_id, product_type, tier_from, tier_to, rate, effective_from, status)
    VALUES(rate_seq.NEXTVAL, 'FD', 10000, 999999, 0.065, SYSDATE, 'ACTIVE');
    INSERT INTO interest_rates(rate_id, product_type, tier_from, tier_to, rate, effective_from, status)
    VALUES(rate_seq.NEXTVAL, 'FD', 1000000, 999999999, 0.07, SYSDATE, 'ACTIVE');
    COMMIT;
END;
/

DECLARE
    v_cid   NUMBER;
BEGIN
    bank_core.login('admin01', 'Admin@12345', '10.0.0.1');

    bank_core.add_customer('Rajan Mehta', DATE '1985-06-15', 'M', 'ABCDE1234F', '123456789012', 'rajan@email.com', '9876543210', '42 MG Road, Mumbai', 1);
    SELECT customer_id INTO v_cid FROM customers WHERE pan_number = 'ABCDE1234F';

    bank_core.update_kyc(v_cid, 'VERIFIED');

    bank_core.open_account(v_cid, 'SAVINGS', 1);
    bank_core.open_account(v_cid, 'CURRENT', 1);
END;
/

DECLARE
    v_acc1  NUMBER;
    v_acc2  NUMBER;
BEGIN
    bank_core.login('teller01', 'Teller@123');

    SELECT account_id INTO v_acc1 FROM accounts WHERE customer_id = (SELECT customer_id FROM customers WHERE pan_number = 'ABCDE1234F') AND ROWNUM = 1;
    SELECT account_id INTO v_acc2 FROM accounts WHERE customer_id = (SELECT customer_id FROM customers WHERE pan_number = 'ABCDE1234F') AND ROWNUM = 1 ORDER BY account_id DESC;

    bank_core.deposit(v_acc1, 500000, 'BRANCH', 'Initial Deposit');
    bank_core.deposit(v_acc1, 100000, 'NEFT', 'Salary Credit');
    bank_core.withdraw(v_acc1, 20000, 'ATM', 'Cash Withdrawal');
    bank_core.transfer(v_acc1, v_acc2, 50000, 'BRANCH', 'Self Transfer');

    bank_core.mini_statement(v_acc1, 10);
    bank_core.account_summary((SELECT customer_id FROM customers WHERE pan_number = 'ABCDE1234F'));
END;
/

DECLARE
    v_cid   NUMBER;
    v_acc   NUMBER;
    v_lid   NUMBER;
    v_fdid  NUMBER;
BEGIN
    SELECT customer_id INTO v_cid FROM customers WHERE pan_number = 'ABCDE1234F';
    SELECT account_id INTO v_acc FROM accounts WHERE customer_id = v_cid AND ROWNUM = 1;

    bank_core.login('teller01', 'Teller@123');

    bank_core.apply_loan(v_cid, 'HOME', 2000000, 8.5, 240, v_acc, 'Property at 42 MG Road');
    SELECT loan_id INTO v_lid FROM loans WHERE customer_id = v_cid ORDER BY loan_id DESC FETCH FIRST 1 ROW ONLY;

    bank_core.logout;

    bank_core.login('admin01', 'Admin@12345');
    bank_core.approve_loan(v_lid);
    bank_core.disburse_loan(v_lid);
    bank_core.logout;

    bank_core.login('teller01', 'Teller@123');
    bank_core.pay_emi(v_lid, NULL, v_acc);

    bank_core.open_fd(v_cid, v_acc, 200000, 365, 'Y');
    SELECT fd_id INTO v_fdid FROM fixed_deposits WHERE customer_id = v_cid ORDER BY fd_id DESC FETCH FIRST 1 ROW ONLY;

    bank_core.issue_card(v_cid, v_acc, 'DEBIT');
    bank_core.issue_card(v_cid, NULL, 'CREDIT', 150000);

    bank_core.setup_standing_instruction(v_acc, v_acc, 5000, 'MONTHLY', ADD_MONTHS(SYSDATE,1), ADD_MONTHS(SYSDATE,12));

    bank_core.loan_statement(v_lid);
    bank_core.fd_summary(v_cid);
    bank_core.logout;

    bank_core.login('auditor01', 'Audit@123');
    bank_core.customer_360(v_cid);
    bank_core.generate_ledger_report(TRUNC(SYSDATE), SYSDATE);
    bank_core.logout;
END;
/
