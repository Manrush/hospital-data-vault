-- =====================================================================
--  Лабораторная работа №2. Вариант 10.
--  Предметная область: «Работа приёмного покоя больницы»
--  Часть 1. Реляционная модель в третьей нормальной форме (3NF)
--  СУБД: PostgreSQL 16
-- =====================================================================

DROP SCHEMA IF EXISTS admission CASCADE;
CREATE SCHEMA admission;
SET search_path TO admission, public;

-- ---------------------------------------------------------------------
-- Справочник МКБ-10
-- ---------------------------------------------------------------------
CREATE TABLE icd10 (
    icd_code      varchar(8)  PRIMARY KEY,
    icd_name      varchar(200) NOT NULL,
    chapter       varchar(120) NOT NULL
);

COMMENT ON TABLE icd10 IS 'Справочник диагнозов МКБ-10';

-- ---------------------------------------------------------------------
-- Пациент
-- ---------------------------------------------------------------------
CREATE TABLE patient (
    patient_id      integer      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    last_name       varchar(60)  NOT NULL,
    first_name      varchar(60)  NOT NULL,
    middle_name     varchar(60),
    birth_date      date         NOT NULL,
    sex             char(1)      NOT NULL CHECK (sex IN ('М', 'Ж')),
    snils           char(11)     NOT NULL UNIQUE,
    policy_number   char(16)     NOT NULL UNIQUE,
    phone           varchar(20),
    address         varchar(200),
    CONSTRAINT chk_patient_birth CHECK (birth_date > DATE '1900-01-01'
                                        AND birth_date < CURRENT_DATE)
);

COMMENT ON TABLE patient IS 'Пациенты, обратившиеся в приёмный покой';

-- ---------------------------------------------------------------------
-- Структурные подразделения стационара
-- ---------------------------------------------------------------------
CREATE TABLE department (
    department_id   integer      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    dept_name       varchar(80)  NOT NULL UNIQUE,
    building        varchar(40)  NOT NULL,
    floor           smallint     NOT NULL CHECK (floor BETWEEN 1 AND 12),
    phone           varchar(20)
);

CREATE TABLE ward (
    ward_id         integer      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department_id   integer      NOT NULL REFERENCES department(department_id),
    ward_number     varchar(10)  NOT NULL,
    profile         varchar(80)  NOT NULL,
    capacity        smallint     NOT NULL CHECK (capacity > 0),
    CONSTRAINT uq_ward UNIQUE (department_id, ward_number)
);

CREATE TABLE bed (
    bed_id          integer      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ward_id         integer      NOT NULL REFERENCES ward(ward_id),
    bed_number      varchar(10)  NOT NULL,
    bed_status      varchar(20)  NOT NULL DEFAULT 'свободна'
                    CHECK (bed_status IN ('свободна', 'занята', 'санитарная обработка')),
    CONSTRAINT uq_bed UNIQUE (ward_id, bed_number)
);

COMMENT ON TABLE bed IS 'Коечный фонд: каждая койка принадлежит палате';

-- ---------------------------------------------------------------------
-- Персонал
-- ---------------------------------------------------------------------
CREATE TABLE staff (
    staff_id        integer      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    last_name       varchar(60)  NOT NULL,
    first_name      varchar(60)  NOT NULL,
    middle_name     varchar(60),
    position        varchar(60)  NOT NULL,
    specialization  varchar(60),
    phone           varchar(20),
    hired_at        date         NOT NULL
);

COMMENT ON TABLE staff IS 'Сотрудники приёмного покоя и отделений';

-- ---------------------------------------------------------------------
-- Направление на госпитализацию
-- ---------------------------------------------------------------------
CREATE TABLE referral (
    referral_id     integer      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id      integer      NOT NULL REFERENCES patient(patient_id),
    referral_date   date         NOT NULL,
    source_org      varchar(120) NOT NULL,
    urgency         varchar(20)  NOT NULL
                    CHECK (urgency IN ('плановая', 'срочная', 'экстренная')),
    icd_code        varchar(8)   REFERENCES icd10(icd_code),
    diagnosis_text  varchar(300)
);

COMMENT ON TABLE referral IS 'Направления (форма 057/у-04) из поликлиник и скорой помощи';

-- ---------------------------------------------------------------------
-- Госпитализация (центральный факт)
-- ---------------------------------------------------------------------
CREATE TABLE admission (
    admission_id    integer      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id      integer      NOT NULL REFERENCES patient(patient_id),
    referral_id     integer      REFERENCES referral(referral_id),
    department_id   integer      NOT NULL REFERENCES department(department_id),
    bed_id          integer      REFERENCES bed(bed_id),
    doctor_id       integer      NOT NULL REFERENCES staff(staff_id),
    admitted_at     timestamp    NOT NULL,
    discharged_at   timestamp,
    admission_type  varchar(20)  NOT NULL
                    CHECK (admission_type IN ('экстренная', 'срочная', 'плановая', 'перевод')),
    icd_code        varchar(8)   REFERENCES icd10(icd_code),
    outcome         varchar(30)
                    CHECK (outcome IN ('выписан', 'переведён', 'отказ от госпитализации', 'летальный исход')),
    CONSTRAINT chk_admission_period CHECK (discharged_at IS NULL OR discharged_at > admitted_at)
);

COMMENT ON TABLE admission IS 'Факт госпитализации пациента через приёмный покой';

-- ---------------------------------------------------------------------
-- Медицинские услуги
-- ---------------------------------------------------------------------
CREATE TABLE service (
    service_id      integer      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    service_code    varchar(12)  NOT NULL UNIQUE,
    service_name    varchar(120) NOT NULL,
    base_price      numeric(10,2) NOT NULL CHECK (base_price >= 0)
);

CREATE TABLE service_provided (
    provided_id     bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    admission_id    integer      NOT NULL REFERENCES admission(admission_id) ON DELETE CASCADE,
    service_id      integer      NOT NULL REFERENCES service(service_id),
    staff_id        integer      NOT NULL REFERENCES staff(staff_id),
    provided_at     timestamp    NOT NULL,
    quantity        smallint     NOT NULL DEFAULT 1 CHECK (quantity > 0),
    amount          numeric(10,2) NOT NULL CHECK (amount >= 0)
);

COMMENT ON TABLE service_provided IS 'Оказанные услуги (строка счёта госпитализации)';

-- ---------------------------------------------------------------------
-- Витальные показатели
-- ---------------------------------------------------------------------
CREATE TABLE vital_sign (
    vital_id        bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    admission_id    integer      NOT NULL REFERENCES admission(admission_id) ON DELETE CASCADE,
    measured_at     timestamp    NOT NULL,
    temperature     numeric(4,1) CHECK (temperature BETWEEN 30 AND 45),
    pulse           smallint     CHECK (pulse BETWEEN 20 AND 250),
    sbp             smallint     CHECK (sbp BETWEEN 40 AND 300),
    dbp             smallint     CHECK (dbp BETWEEN 20 AND 200),
    spo2            smallint     CHECK (spo2 BETWEEN 50 AND 100),
    staff_id        integer      NOT NULL REFERENCES staff(staff_id),
    CONSTRAINT chk_bp CHECK (dbp IS NULL OR sbp IS NULL OR sbp > dbp)
);

-- ---------------------------------------------------------------------
-- Лабораторные исследования
-- ---------------------------------------------------------------------
CREATE TABLE lab_test (
    lab_id          bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    admission_id    integer      NOT NULL REFERENCES admission(admission_id) ON DELETE CASCADE,
    test_code       varchar(12)  NOT NULL,
    test_name       varchar(120) NOT NULL,
    ordered_at      timestamp    NOT NULL,
    result_value    numeric(10,3),
    unit            varchar(20),
    ref_min         numeric(10,3),
    ref_max         numeric(10,3),
    staff_id        integer      NOT NULL REFERENCES staff(staff_id),
    CONSTRAINT chk_lab_ref CHECK (ref_min IS NULL OR ref_max IS NULL OR ref_min <= ref_max)
);

-- ---------------------------------------------------------------------
-- Индексы
-- ---------------------------------------------------------------------
CREATE INDEX idx_admission_patient  ON admission (patient_id);
CREATE INDEX idx_admission_period   ON admission (admitted_at, discharged_at);
CREATE INDEX idx_provided_admission ON service_provided (admission_id);
CREATE INDEX idx_vital_admission    ON vital_sign (admission_id);
CREATE INDEX idx_lab_admission      ON lab_test (admission_id);

-- =====================================================================
--  Проверка модели: нормальные формы
-- =====================================================================
-- 1НФ: все атрибуты атомарны, повторяющихся групп нет: услуги, витальные
--      показатели и анализы вынесены в отдельные таблицы-строки.
-- 2НФ: во всех таблицах первичный ключ простой (суррогатный), поэтому
--      частичных зависимостей от части ключа быть не может; естественные
--      ключи (snils, policy_number, service_code) объявлены UNIQUE.
-- 3НФ: устранены транзитивные зависимости:
--      * название отделения хранится только в department, а не в ward/bed;
--      * название диагноза — только в icd10, в admission/referral хранится код;
--      * цена услуги — в service, а в service_provided хранится фактическая сумма;
--      * ФИО врача — в staff, в admission хранится doctor_id.
