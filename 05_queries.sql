-- =====================================================================
--  ЛР №2. Аналитические запросы: сравнение модели 3NF и Data Vault
-- =====================================================================
SET search_path TO admission, vault, public;

\echo '=== 1. Сводка по отделениям: госпитализации, койко-дни, летальность ==='
SELECT d.dept_name                                        AS "Отделение",
       count(*)                                           AS "Госпитализаций",
       count(*) FILTER (WHERE a.discharged_at IS NOT NULL) AS "Завершено",
       round(avg(EXTRACT(EPOCH FROM (a.discharged_at - a.admitted_at)) / 86400)::numeric, 1)
                                                          AS "Ср. койко-дней",
       count(*) FILTER (WHERE a.outcome = 'летальный исход') AS "Летальных"
FROM admission.admission a
JOIN admission.department d ON d.department_id = a.department_id
GROUP BY d.dept_name
ORDER BY "Госпитализаций" DESC;

\echo ''
\echo '=== 2. ТОП-5 услуг по выручке ==='
SELECT sv.service_name                    AS "Услуга",
       sum(sp.quantity)                   AS "Кол-во",
       sum(sp.amount)                     AS "Выручка, руб.",
       count(DISTINCT sp.admission_id)    AS "Госпитализаций"
FROM admission.service_provided sp
JOIN admission.service sv ON sv.service_id = sp.service_id
GROUP BY sv.service_name
ORDER BY "Выручка, руб." DESC
LIMIT 5;

\echo ''
\echo '=== 3. Структура госпитализаций по типу и исходу ==='
SELECT a.admission_type AS "Тип госпитализации",
       count(*) FILTER (WHERE a.outcome = 'выписан')                 AS "Выписан",
       count(*) FILTER (WHERE a.outcome = 'переведён')               AS "Переведён",
       count(*) FILTER (WHERE a.outcome = 'отказ от госпитализации') AS "Отказ",
       count(*)                                                      AS "Всего"
FROM admission.admission a
GROUP BY a.admission_type
ORDER BY "Всего" DESC;

\echo ''
\echo '=== 4. Пациенты с отклонениями лабораторных показателей ==='
SELECT p.last_name || ' ' || p.first_name AS "Пациент",
       lt.test_name                        AS "Показатель",
       lt.result_value || ' ' || lt.unit    AS "Результат",
       lt.ref_min || '–' || lt.ref_max     AS "Норма",
       CASE WHEN lt.result_value < lt.ref_min THEN 'ниже нормы'
            WHEN lt.result_value > lt.ref_max THEN 'выше нормы'
            ELSE 'норма' END               AS "Оценка"
FROM admission.lab_test lt
JOIN admission.admission a ON a.admission_id = lt.admission_id
JOIN admission.patient p   ON p.patient_id = a.patient_id
WHERE lt.result_value NOT BETWEEN lt.ref_min AND lt.ref_max
ORDER BY p.last_name, lt.test_name;

\echo ''
\echo '=== 5. Средние показатели при поступлении по диагнозам ==='
SELECT i.icd_code || ' — ' || i.icd_name          AS "Диагноз",
       count(*)                                   AS "Наблюдений",
       round(avg(v.temperature), 1)               AS "t°",
       round(avg(v.pulse))                        AS "Пульс",
       round(avg(v.sbp)) || '/' || round(avg(v.dbp)) AS "АД",
       round(avg(v.spo2))                         AS "SpO2, %"
FROM admission.vital_sign v
JOIN admission.admission a ON a.admission_id = v.admission_id
JOIN admission.icd10 i     ON i.icd_code = a.icd_code
GROUP BY i.icd_code, i.icd_name
ORDER BY "Наблюдений" DESC;

\echo ''
\echo '=== 6. Data Vault: текущее состояние пациентов (последняя версия спутника) ==='
SELECT DISTINCT ON (s.hub_patient_hk)
       h.patient_bk                        AS "СНИЛС",
       s.last_name || ' ' || s.first_name || ' ' || coalesce(s.middle_name, '') AS "ФИО",
       s.birth_date                        AS "Дата рождения",
       s.phone                             AS "Телефон",
       s.load_dts::date                     AS "Загружено"
FROM vault.hub_patient h
JOIN vault.sat_patient_details s ON s.hub_patient_hk = h.hub_patient_hk
ORDER BY s.hub_patient_hk, s.load_dts DESC
LIMIT 6;

\echo ''
\echo '=== 7. Data Vault: госпитализации с расшифровкой измерений ==='
SELECT lp.patient_bk              AS "Пациент (СНИЛС)",
       dd.department_bk           AS "Отделение",
       sd.icd_code                AS "МКБ",
       sd.admitted_at::date       AS "Дата поступления",
       sd.outcome                 AS "Исход",
       sd.hashdiff                AS "Hashdiff"
FROM vault.link_admission l
JOIN vault.hub_patient lp          ON lp.hub_patient_hk = l.hub_patient_hk
JOIN vault.hub_department dd       ON dd.hub_department_hk = l.hub_department_hk
JOIN vault.sat_admission_details sd ON sd.link_admission_hk = l.link_admission_hk
ORDER BY sd.admitted_at
LIMIT 8;

\echo ''
\echo '=== 8. Data Vault: объём спутников ==='
SELECT 'sat_patient_details' AS "Спутник", count(*) AS "Записей" FROM vault.sat_patient_details
UNION ALL SELECT 'sat_admission_details', count(*) FROM vault.sat_admission_details
UNION ALL SELECT 'sat_service_provided_details', count(*) FROM vault.sat_service_provided_details
UNION ALL SELECT 'sat_vital_details', count(*) FROM vault.sat_vital_details
UNION ALL SELECT 'sat_lab_test_details', count(*) FROM vault.sat_lab_test_details;
