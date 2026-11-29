-- =====================================================================
--  Лабораторная работа №2. Вариант 10.
--  Часть 2. Модель Data Vault 2.0 на той же предметной области
--  (приёмный покой больницы). СУБД: PostgreSQL 16
--
--  Схема: hub -> link -> satellite.
--  * Бизнес-ключи хабов: естественные идентификаторы источника (СНИЛС,
--    табельный номер, код МКБ, код услуги и т. д.).
--  * Хеш-ключи: md5(бизнес-ключ) — неизменяемы, не зависят от СУБД.
--  * Спутники хранят описательные атрибуты и hashdiff для отслеживания
--    истории изменений (insert-only, без UPDATE).
-- =====================================================================

DROP SCHEMA IF EXISTS vault CASCADE;
CREATE SCHEMA vault;
SET search_path TO vault, public;

-- ---------------------------------------------------------------------
-- ХАБЫ (Hubs)
-- ---------------------------------------------------------------------
CREATE TABLE hub_patient (
    hub_patient_hk   char(32)     PRIMARY KEY,
    patient_bk       char(11)     NOT NULL UNIQUE,          -- СНИЛС
    load_dts         timestamp    NOT NULL DEFAULT now(),
    rec_src          varchar(100) NOT NULL
);
COMMENT ON TABLE hub_patient IS 'Хаб «Пациент», бизнес-ключ — СНИЛС';

CREATE TABLE hub_staff (
    hub_staff_hk     char(32)     PRIMARY KEY,
    staff_bk         varchar(40)  NOT NULL UNIQUE,          -- табельный номер
    load_dts         timestamp    NOT NULL DEFAULT now(),
    rec_src          varchar(100) NOT NULL
);

CREATE TABLE hub_department (
    hub_department_hk char(32)    PRIMARY KEY,
    department_bk     varchar(80) NOT NULL UNIQUE,          -- наименование отделения
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

CREATE TABLE hub_ward (
    hub_ward_hk      char(32)     PRIMARY KEY,
    ward_bk           varchar(40) NOT NULL UNIQUE,          -- «корпус-палата»
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

CREATE TABLE hub_bed (
    hub_bed_hk       char(32)     PRIMARY KEY,
    bed_bk            varchar(40) NOT NULL UNIQUE,          -- «палата-койка»
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

CREATE TABLE hub_icd (
    hub_icd_hk       char(32)     PRIMARY KEY,
    icd_bk            varchar(8)  NOT NULL UNIQUE,          -- код МКБ-10
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

CREATE TABLE hub_service (
    hub_service_hk   char(32)     PRIMARY KEY,
    service_bk        varchar(12) NOT NULL UNIQUE,          -- код услуги
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

CREATE TABLE hub_referral (
    hub_referral_hk  char(32)     PRIMARY KEY,
    referral_bk       varchar(40) NOT NULL UNIQUE,          -- номер направления
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

-- ---------------------------------------------------------------------
-- СВЯЗИ (Links)
-- ---------------------------------------------------------------------
CREATE TABLE link_admission (
    link_admission_hk char(32)    PRIMARY KEY,
    hub_patient_hk    char(32)    NOT NULL REFERENCES hub_patient(hub_patient_hk),
    hub_referral_hk   char(32)             REFERENCES hub_referral(hub_referral_hk),
    hub_department_hk char(32)    NOT NULL REFERENCES hub_department(hub_department_hk),
    hub_bed_hk        char(32)             REFERENCES hub_bed(hub_bed_hk),
    hub_staff_hk      char(32)    NOT NULL REFERENCES hub_staff(hub_staff_hk),
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);
COMMENT ON TABLE link_admission IS 'Связь «госпитализация»: пациент + направление + отделение + койка + врач';

CREATE TABLE link_service_provided (
    link_sp_hk        char(32)    PRIMARY KEY,
    link_admission_hk char(32)    NOT NULL REFERENCES link_admission(link_admission_hk),
    hub_service_hk    char(32)    NOT NULL REFERENCES hub_service(hub_service_hk),
    hub_staff_hk      char(32)    NOT NULL REFERENCES hub_staff(hub_staff_hk),
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

CREATE TABLE link_lab_test (
    link_lab_hk       char(32)    PRIMARY KEY,
    link_admission_hk char(32)    NOT NULL REFERENCES link_admission(link_admission_hk),
    hub_staff_hk      char(32)    NOT NULL REFERENCES hub_staff(hub_staff_hk),
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

CREATE TABLE link_vital (
    link_vital_hk     char(32)    PRIMARY KEY,
    link_admission_hk char(32)    NOT NULL REFERENCES link_admission(link_admission_hk),
    hub_staff_hk      char(32)    NOT NULL REFERENCES hub_staff(hub_staff_hk),
    load_dts          timestamp   NOT NULL DEFAULT now(),
    rec_src           varchar(100) NOT NULL
);

-- ---------------------------------------------------------------------
-- СПУТНИКИ (Satellites)
-- ---------------------------------------------------------------------
CREATE TABLE sat_patient_details (
    hub_patient_hk  char(32)     NOT NULL REFERENCES hub_patient(hub_patient_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    last_name       varchar(60)  NOT NULL,
    first_name      varchar(60)  NOT NULL,
    middle_name     varchar(60),
    birth_date      date         NOT NULL,
    sex             char(1)      NOT NULL,
    policy_number   char(16)     NOT NULL,
    phone           varchar(20),
    address         varchar(200),
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (hub_patient_hk, load_dts)
);

CREATE TABLE sat_staff_details (
    hub_staff_hk    char(32)     NOT NULL REFERENCES hub_staff(hub_staff_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    last_name       varchar(60)  NOT NULL,
    first_name      varchar(60)  NOT NULL,
    middle_name     varchar(60),
    position        varchar(60)  NOT NULL,
    specialization  varchar(60),
    phone           varchar(20),
    hired_at        date         NOT NULL,
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (hub_staff_hk, load_dts)
);

CREATE TABLE sat_department_details (
    hub_department_hk char(32)   NOT NULL REFERENCES hub_department(hub_department_hk),
    load_dts          timestamp  NOT NULL,
    hashdiff          char(32)   NOT NULL,
    building          varchar(40) NOT NULL,
    floor             smallint   NOT NULL,
    phone             varchar(20),
    rec_src           varchar(100) NOT NULL,
    PRIMARY KEY (hub_department_hk, load_dts)
);

CREATE TABLE sat_ward_details (
    hub_ward_hk     char(32)     NOT NULL REFERENCES hub_ward(hub_ward_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    profile         varchar(80)  NOT NULL,
    capacity        smallint     NOT NULL,
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (hub_ward_hk, load_dts)
);

CREATE TABLE sat_bed_details (
    hub_bed_hk      char(32)     NOT NULL REFERENCES hub_bed(hub_bed_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    bed_status      varchar(20)  NOT NULL,
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (hub_bed_hk, load_dts)
);

CREATE TABLE sat_icd_details (
    hub_icd_hk      char(32)     NOT NULL REFERENCES hub_icd(hub_icd_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    icd_name        varchar(200) NOT NULL,
    chapter         varchar(120) NOT NULL,
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (hub_icd_hk, load_dts)
);

CREATE TABLE sat_service_details (
    hub_service_hk  char(32)     NOT NULL REFERENCES hub_service(hub_service_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    service_name    varchar(120) NOT NULL,
    base_price      numeric(10,2) NOT NULL,
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (hub_service_hk, load_dts)
);

CREATE TABLE sat_referral_details (
    hub_referral_hk char(32)     NOT NULL REFERENCES hub_referral(hub_referral_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    referral_date   date         NOT NULL,
    source_org      varchar(120) NOT NULL,
    urgency         varchar(20)  NOT NULL,
    diagnosis_text  varchar(300),
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (hub_referral_hk, load_dts)
);

CREATE TABLE sat_admission_details (
    link_admission_hk char(32)   NOT NULL REFERENCES link_admission(link_admission_hk),
    load_dts          timestamp  NOT NULL,
    hashdiff          char(32)   NOT NULL,
    admitted_at       timestamp  NOT NULL,
    discharged_at     timestamp,
    admission_type    varchar(20) NOT NULL,
    icd_code          varchar(8),
    outcome           varchar(30),
    rec_src           varchar(100) NOT NULL,
    PRIMARY KEY (link_admission_hk, load_dts)
);

CREATE TABLE sat_service_provided_details (
    link_sp_hk      char(32)     NOT NULL REFERENCES link_service_provided(link_sp_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    provided_at     timestamp    NOT NULL,
    quantity        smallint     NOT NULL,
    amount          numeric(10,2) NOT NULL,
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (link_sp_hk, load_dts)
);

CREATE TABLE sat_lab_test_details (
    link_lab_hk     char(32)     NOT NULL REFERENCES link_lab_test(link_lab_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    test_code       varchar(12)  NOT NULL,
    test_name       varchar(120) NOT NULL,
    ordered_at      timestamp    NOT NULL,
    result_value    numeric(10,3),
    unit            varchar(20),
    ref_min         numeric(10,3),
    ref_max         numeric(10,3),
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (link_lab_hk, load_dts)
);

CREATE TABLE sat_vital_details (
    link_vital_hk   char(32)     NOT NULL REFERENCES link_vital(link_vital_hk),
    load_dts        timestamp    NOT NULL,
    hashdiff        char(32)     NOT NULL,
    measured_at     timestamp    NOT NULL,
    temperature     numeric(4,1),
    pulse           smallint,
    sbp             smallint,
    dbp             smallint,
    spo2            smallint,
    rec_src         varchar(100) NOT NULL,
    PRIMARY KEY (link_vital_hk, load_dts)
);
