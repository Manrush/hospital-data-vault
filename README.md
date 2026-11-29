# hospital-data-vault

Учебный проект по дисциплине «Хранилища данных и технологий Big Data».

Предметная область — **работа приёмного покоя больницы** (вариант 10).

В репозитории собраны SQL-скрипты двух моделей одной и той же предметной области:

| Файл | Назначение |
|---|---|
| `01_3nf_schema.sql` | DDL реляционной модели в третьей нормальной форме (PostgreSQL 16) |
| `02_3nf_data.sql` | Тестовые данные: пациенты, направления, госпитализации, услуги, анализы |
| `03_dv_schema.sql` | DDL модели Data Vault 2.0: хабы, связи, спутники |
| `04_dv_load.sql` | Загрузка Data Vault из модели 3NF (хеш-ключи, hashdiff, insert-only) |
| `05_queries.sql` | Аналитические запросы к обеим моделям |
| `results/queries_output.txt` | Фактический вывод запросов на тестовых данных |

## Модель 3NF

Основные сущности: `patient`, `referral`, `admission`, `department`, `ward`, `bed`,
`staff`, `service`, `service_provided`, `vital_sign`, `lab_test`, справочник `icd10`.

Нормализация доведена до 3NF: справочники вынесены, транзитивные зависимости
(название отделения, цена услуги, наименование диагноза, ФИО врача) устранены.

## Модель Data Vault

* **Хабы** (8): `hub_patient`, `hub_staff`, `hub_department`, `hub_ward`, `hub_bed`,
  `hub_icd`, `hub_service`, `hub_referral`.
* **Связи** (4): `link_admission`, `link_service_provided`, `link_lab_test`, `link_vital`.
* **Спутники** (12): описательные атрибуты хабов и связей, `hashdiff` для отслеживания
  изменений, загрузка только вставкой (insert-only).

## Запуск

```bash
createdb dv_lab
psql -d dv_lab -f 01_3nf_schema.sql
psql -d dv_lab -f 02_3nf_data.sql
psql -d dv_lab -f 03_dv_schema.sql
psql -d dv_lab -f 04_dv_load.sql
psql -d dv_lab -f 05_queries.sql
```

## Автор

Мансуров Р. Л., группа 231-363, 2026 г.
