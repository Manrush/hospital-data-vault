-- =====================================================================
--  ЛР №2, часть 2. Загрузка Data Vault из нормализованной модели 3NF.
--  Загрузка выполняется в порядке: хабы -> связи -> спутники.
--  hashdiff = md5(конкатенация описательных атрибутов) — используется
--  для обнаружения изменений при повторной загрузке (insert-only).
-- =====================================================================
SET search_path TO vault, admission, public;

TRUNCATE vault.sat_vital_details, vault.sat_lab_test_details,
         vault.sat_service_provided_details, vault.sat_admission_details,
         vault.sat_referral_details, vault.sat_service_details,
         vault.sat_icd_details, vault.sat_bed_details, vault.sat_ward_details,
         vault.sat_department_details, vault.sat_staff_details, vault.sat_patient_details,
         vault.link_vital, vault.link_lab_test, vault.link_service_provided,
         vault.link_admission, vault.hub_referral, vault.hub_service, vault.hub_icd,
         vault.hub_bed, vault.hub_ward, vault.hub_department, vault.hub_staff, vault.hub_patient
CASCADE;

-- ---------------------------------------------------------------------
-- 1. Хабы
-- ---------------------------------------------------------------------
INSERT INTO vault.hub_patient (hub_patient_hk, patient_bk, load_dts, rec_src)
SELECT md5(p.snils)::char(32), p.snils, now(), 'admission.patient'
FROM admission.patient p;

INSERT INTO vault.hub_staff (hub_staff_hk, staff_bk, load_dts, rec_src)
SELECT md5('STF-' || lpad(s.staff_id::text, 4, '0'))::char(32),
       'STF-' || lpad(s.staff_id::text, 4, '0'), now(), 'admission.staff'
FROM admission.staff s;

INSERT INTO vault.hub_department (hub_department_hk, department_bk, load_dts, rec_src)
SELECT md5(d.dept_name)::char(32), d.dept_name, now(), 'admission.department'
FROM admission.department d;

INSERT INTO vault.hub_ward (hub_ward_hk, ward_bk, load_dts, rec_src)
SELECT md5(d.dept_name || '/' || w.ward_number)::char(32),
       d.dept_name || '/' || w.ward_number, now(), 'admission.ward'
FROM admission.ward w
JOIN admission.department d ON d.department_id = w.department_id;

INSERT INTO vault.hub_bed (hub_bed_hk, bed_bk, load_dts, rec_src)
SELECT md5(d.dept_name || '/' || w.ward_number || '/' || b.bed_number)::char(32),
       d.dept_name || '/' || w.ward_number || '/' || b.bed_number, now(), 'admission.bed'
FROM admission.bed b
JOIN admission.ward w ON w.ward_id = b.ward_id
JOIN admission.department d ON d.department_id = w.department_id;

INSERT INTO vault.hub_icd (hub_icd_hk, icd_bk, load_dts, rec_src)
SELECT md5(i.icd_code)::char(32), i.icd_code, now(), 'admission.icd10'
FROM admission.icd10 i;

INSERT INTO vault.hub_service (hub_service_hk, service_bk, load_dts, rec_src)
SELECT md5(s.service_code)::char(32), s.service_code, now(), 'admission.service'
FROM admission.service s;

INSERT INTO vault.hub_referral (hub_referral_hk, referral_bk, load_dts, rec_src)
SELECT md5('REF-' || lpad(r.referral_id::text, 5, '0'))::char(32),
       'REF-' || lpad(r.referral_id::text, 5, '0'), now(), 'admission.referral'
FROM admission.referral r;

-- ---------------------------------------------------------------------
-- 2. Связи
-- ---------------------------------------------------------------------
INSERT INTO vault.link_admission (link_admission_hk, hub_patient_hk, hub_referral_hk,
                                  hub_department_hk, hub_bed_hk, hub_staff_hk, load_dts, rec_src)
SELECT md5('ADM|' || p.snils || '|' || to_char(a.admitted_at, 'YYYY-MM-DD HH24:MI'))::char(32),
       md5(p.snils)::char(32),
       md5('REF-' || lpad(r.referral_id::text, 5, '0'))::char(32),
       md5(d.dept_name)::char(32),
       CASE WHEN b.bed_id IS NULL THEN NULL
            ELSE md5(d2.dept_name || '/' || w.ward_number || '/' || b.bed_number)::char(32) END,
       md5('STF-' || lpad(s.staff_id::text, 4, '0'))::char(32),
       now(), 'admission.admission'
FROM admission.admission a
JOIN admission.patient p     ON p.patient_id = a.patient_id
JOIN admission.department d  ON d.department_id = a.department_id
JOIN admission.staff s       ON s.staff_id = a.doctor_id
LEFT JOIN admission.referral r ON r.referral_id = a.referral_id
LEFT JOIN admission.bed b      ON b.bed_id = a.bed_id
LEFT JOIN admission.ward w     ON w.ward_id = b.ward_id
LEFT JOIN admission.department d2 ON d2.department_id = w.department_id;

INSERT INTO vault.link_service_provided (link_sp_hk, link_admission_hk, hub_service_hk, hub_staff_hk, load_dts, rec_src)
SELECT md5(l.link_admission_hk || '|' || sv.service_code || '|' ||
           to_char(sp.provided_at, 'YYYY-MM-DD HH24:MI:SS'))::char(32),
       l.link_admission_hk,
       md5(sv.service_code)::char(32),
       md5('STF-' || lpad(s.staff_id::text, 4, '0'))::char(32),
       now(), 'admission.service_provided'
FROM admission.service_provided sp
JOIN admission.admission a ON a.admission_id = sp.admission_id
JOIN admission.patient p   ON p.patient_id = a.patient_id
JOIN admission.service sv  ON sv.service_id = sp.service_id
JOIN admission.staff s     ON s.staff_id = sp.staff_id
JOIN vault.link_admission l
  ON l.link_admission_hk = md5('ADM|' || p.snils || '|' || to_char(a.admitted_at, 'YYYY-MM-DD HH24:MI'))::char(32);

INSERT INTO vault.link_lab_test (link_lab_hk, link_admission_hk, hub_staff_hk, load_dts, rec_src)
SELECT md5(l.link_admission_hk || '|' || lt.test_code || '|' ||
           to_char(lt.ordered_at, 'YYYY-MM-DD HH24:MI:SS'))::char(32),
       l.link_admission_hk,
       md5('STF-' || lpad(lt.staff_id::text, 4, '0'))::char(32),
       now(), 'admission.lab_test'
FROM admission.lab_test lt
JOIN admission.admission a ON a.admission_id = lt.admission_id
JOIN admission.patient p   ON p.patient_id = a.patient_id
JOIN vault.link_admission l
  ON l.link_admission_hk = md5('ADM|' || p.snils || '|' || to_char(a.admitted_at, 'YYYY-MM-DD HH24:MI'))::char(32);

INSERT INTO vault.link_vital (link_vital_hk, link_admission_hk, hub_staff_hk, load_dts, rec_src)
SELECT md5(l.link_admission_hk || '|' || to_char(v.measured_at, 'YYYY-MM-DD HH24:MI:SS'))::char(32),
       l.link_admission_hk,
       md5('STF-' || lpad(v.staff_id::text, 4, '0'))::char(32),
       now(), 'admission.vital_sign'
FROM admission.vital_sign v
JOIN admission.admission a ON a.admission_id = v.admission_id
JOIN admission.patient p   ON p.patient_id = a.patient_id
JOIN vault.link_admission l
  ON l.link_admission_hk = md5('ADM|' || p.snils || '|' || to_char(a.admitted_at, 'YYYY-MM-DD HH24:MI'))::char(32);

-- ---------------------------------------------------------------------
-- 3. Спутники
-- ---------------------------------------------------------------------
INSERT INTO vault.sat_patient_details
SELECT md5(p.snils)::char(32), now(),
       md5(concat_ws('|', p.last_name, p.first_name, p.middle_name, p.birth_date::text,
                     p.sex, p.policy_number, p.phone, p.address))::char(32),
       p.last_name, p.first_name, p.middle_name, p.birth_date, p.sex,
       p.policy_number, p.phone, p.address, 'admission.patient'
FROM admission.patient p;

INSERT INTO vault.sat_staff_details
SELECT md5('STF-' || lpad(s.staff_id::text, 4, '0'))::char(32), now(),
       md5(concat_ws('|', s.last_name, s.first_name, s.middle_name, s.position,
                     s.specialization, s.phone, s.hired_at::text))::char(32),
       s.last_name, s.first_name, s.middle_name, s.position, s.specialization,
       s.phone, s.hired_at, 'admission.staff'
FROM admission.staff s;

INSERT INTO vault.sat_department_details
SELECT md5(d.dept_name)::char(32), now(),
       md5(concat_ws('|', d.building, d.floor::text, d.phone))::char(32),
       d.building, d.floor, d.phone, 'admission.department'
FROM admission.department d;

INSERT INTO vault.sat_ward_details
SELECT md5(dp.dept_name || '/' || w.ward_number)::char(32), now(),
       md5(concat_ws('|', w.profile, w.capacity::text))::char(32),
       w.profile, w.capacity, 'admission.ward'
FROM admission.ward w
JOIN admission.department dp ON dp.department_id = w.department_id;

INSERT INTO vault.sat_bed_details
SELECT md5(dp.dept_name || '/' || w.ward_number || '/' || b.bed_number)::char(32), now(),
       md5(b.bed_status)::char(32), b.bed_status, 'admission.bed'
FROM admission.bed b
JOIN admission.ward w ON w.ward_id = b.ward_id
JOIN admission.department dp ON dp.department_id = w.department_id;

INSERT INTO vault.sat_icd_details
SELECT md5(i.icd_code)::char(32), now(),
       md5(concat_ws('|', i.icd_name, i.chapter))::char(32),
       i.icd_name, i.chapter, 'admission.icd10'
FROM admission.icd10 i;

INSERT INTO vault.sat_service_details
SELECT md5(s.service_code)::char(32), now(),
       md5(concat_ws('|', s.service_name, s.base_price::text))::char(32),
       s.service_name, s.base_price, 'admission.service'
FROM admission.service s;

INSERT INTO vault.sat_referral_details
SELECT md5('REF-' || lpad(r.referral_id::text, 5, '0'))::char(32), now(),
       md5(concat_ws('|', r.referral_date::text, r.source_org, r.urgency, r.diagnosis_text))::char(32),
       r.referral_date, r.source_org, r.urgency, r.diagnosis_text, 'admission.referral'
FROM admission.referral r;

INSERT INTO vault.sat_admission_details
SELECT l.link_admission_hk, now(),
       md5(concat_ws('|', a.admitted_at::text, a.discharged_at::text, a.admission_type,
                     a.icd_code, a.outcome))::char(32),
       a.admitted_at, a.discharged_at, a.admission_type, a.icd_code, a.outcome,
       'admission.admission'
FROM admission.admission a
JOIN admission.patient p ON p.patient_id = a.patient_id
JOIN vault.link_admission l
  ON l.link_admission_hk = md5('ADM|' || p.snils || '|' || to_char(a.admitted_at, 'YYYY-MM-DD HH24:MI'))::char(32);

INSERT INTO vault.sat_service_provided_details
SELECT md5(l.link_admission_hk || '|' || sv.service_code || '|' ||
           to_char(sp.provided_at, 'YYYY-MM-DD HH24:MI:SS'))::char(32), now(),
       md5(concat_ws('|', sp.provided_at::text, sp.quantity::text, sp.amount::text))::char(32),
       sp.provided_at, sp.quantity, sp.amount, 'admission.service_provided'
FROM admission.service_provided sp
JOIN admission.admission a ON a.admission_id = sp.admission_id
JOIN admission.patient p   ON p.patient_id = a.patient_id
JOIN admission.service sv  ON sv.service_id = sp.service_id
JOIN vault.link_admission l
  ON l.link_admission_hk = md5('ADM|' || p.snils || '|' || to_char(a.admitted_at, 'YYYY-MM-DD HH24:MI'))::char(32);

INSERT INTO vault.sat_lab_test_details
SELECT md5(l.link_admission_hk || '|' || lt.test_code || '|' ||
           to_char(lt.ordered_at, 'YYYY-MM-DD HH24:MI:SS'))::char(32), now(),
       md5(concat_ws('|', lt.test_code, lt.test_name, lt.ordered_at::text,
                     lt.result_value::text, lt.unit, lt.ref_min::text, lt.ref_max::text))::char(32),
       lt.test_code, lt.test_name, lt.ordered_at, lt.result_value, lt.unit,
       lt.ref_min, lt.ref_max, 'admission.lab_test'
FROM admission.lab_test lt
JOIN admission.admission a ON a.admission_id = lt.admission_id
JOIN admission.patient p   ON p.patient_id = a.patient_id
JOIN vault.link_admission l
  ON l.link_admission_hk = md5('ADM|' || p.snils || '|' || to_char(a.admitted_at, 'YYYY-MM-DD HH24:MI'))::char(32);

INSERT INTO vault.sat_vital_details
SELECT md5(l.link_admission_hk || '|' || to_char(v.measured_at, 'YYYY-MM-DD HH24:MI:SS'))::char(32), now(),
       md5(concat_ws('|', v.measured_at::text, v.temperature::text, v.pulse::text,
                     v.sbp::text, v.dbp::text, v.spo2::text))::char(32),
       v.measured_at, v.temperature, v.pulse, v.sbp, v.dbp, v.spo2, 'admission.vital_sign'
FROM admission.vital_sign v
JOIN admission.admission a ON a.admission_id = v.admission_id
JOIN admission.patient p   ON p.patient_id = a.patient_id
JOIN vault.link_admission l
  ON l.link_admission_hk = md5('ADM|' || p.snils || '|' || to_char(a.admitted_at, 'YYYY-MM-DD HH24:MI'))::char(32);

-- ---------------------------------------------------------------------
-- 4. Проверка загрузки
-- ---------------------------------------------------------------------
SELECT 'hub_patient' AS объект, count(*) FROM vault.hub_patient
UNION ALL SELECT 'hub_staff', count(*) FROM vault.hub_staff
UNION ALL SELECT 'hub_department', count(*) FROM vault.hub_department
UNION ALL SELECT 'hub_ward', count(*) FROM vault.hub_ward
UNION ALL SELECT 'hub_bed', count(*) FROM vault.hub_bed
UNION ALL SELECT 'hub_icd', count(*) FROM vault.hub_icd
UNION ALL SELECT 'hub_service', count(*) FROM vault.hub_service
UNION ALL SELECT 'hub_referral', count(*) FROM vault.hub_referral
UNION ALL SELECT 'link_admission', count(*) FROM vault.link_admission
UNION ALL SELECT 'link_service_provided', count(*) FROM vault.link_service_provided
UNION ALL SELECT 'link_lab_test', count(*) FROM vault.link_lab_test
UNION ALL SELECT 'link_vital', count(*) FROM vault.link_vital;
