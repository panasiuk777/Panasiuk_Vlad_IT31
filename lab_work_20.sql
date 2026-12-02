-- Практична робота 20
-- Тема: Створення та застосування Views у PostgreSQL
-- Варіант 3: Кінотеатр
-- Vlad Panasiuk, IT31
-- База: cinema_db (таблиці movies, halls, screenings з Практики 19)

-- Завдання 1. Подання-фільтр
-- Сімейні фільми: вікове обмеження до 12 років включно.
CREATE VIEW movies_family AS
SELECT id, title, genre, duration_min, age_rating
FROM movies
WHERE age_rating <= 12;

SELECT * FROM movies_family;
SELECT COUNT(*) FROM movies_family;   -- очікується 10 (9 з перенесених даних + тестовий фільм з Практики 19)

-- Завдання 2. Подання завжди актуальне
SELECT COUNT(*) FROM movies_family;   -- до INSERT: 10

INSERT INTO movies (title, genre, duration_min, year, age_rating)
VALUES ('Мультик для всіх', 'Мультфільм', 90, 2025, 0);

SELECT COUNT(*) FROM movies_family;   -- після INSERT: 11 (без жодної додаткової команди)
SELECT * FROM movies_family ORDER BY id DESC LIMIT 1;

-- Завдання 3. Запис через просте подання
-- age_rating навмисно не вказано: його немає в INSERT, тому колонка отримає DEFAULT,
-- а year (немає в поданні взагалі) отримає NULL.
INSERT INTO movies_family (title, genre, duration_min)
VALUES ('Запис через подання', 'Комедія', 95);

SELECT id, title, genre, duration_min, year, age_rating
FROM movies
WHERE title = 'Запис через подання';
-- очікується: year = NULL, age_rating = 0 (DEFAULT)

-- Завдання 4. Матеріалізоване подання і REFRESH
CREATE MATERIALIZED VIEW movies_family_mat AS
SELECT id, title, genre, duration_min, age_rating
FROM movies
WHERE age_rating <= 12;

SELECT COUNT(*) FROM movies_family;       -- 12
SELECT COUNT(*) FROM movies_family_mat;   -- 12 (знімок щойно створено)

INSERT INTO movies (title, genre, duration_min, year, age_rating)
VALUES ('Новий сімейний фільм', 'Пригоди', 100, 2026, 6);

SELECT COUNT(*) FROM movies_family;       -- 13 (звичайне подання бачить одразу)
SELECT COUNT(*) FROM movies_family_mat;   -- 12 (ще старий знімок)

REFRESH MATERIALIZED VIEW movies_family_mat;

SELECT COUNT(*) FROM movies_family_mat;   -- 13 (підхопило нові дані лише після REFRESH)

-- Завдання 5. CREATE OR REPLACE VIEW
-- Нову колонку year додано лише в кінець списку (наявні колонки не змінюємо).
CREATE OR REPLACE VIEW movies_family AS
SELECT id, title, genre, duration_min, age_rating, year
FROM movies
WHERE age_rating <= 12;

SELECT * FROM movies_family;   -- тепер є колонка year, DROP VIEW не потрібен

-- Завдання 6. Які подання можна змінювати
-- 6.1. Подання з JOIN
CREATE VIEW screenings_details AS
SELECT s.id, m.title, h.name AS hall_name, s.screening_date, s.start_time, s.ticket_price
FROM screenings s
JOIN movies m ON m.id = s.movie_id
JOIN halls h ON h.id = s.hall_id;

SELECT * FROM screenings_details;

-- Очікувано помилка (виконати й зафіксувати точний текст):
INSERT INTO screenings_details (title, hall_name, screening_date, start_time, ticket_price)
VALUES ('Тест', 'Зал 1', '2026-12-10', '18:00', 100);
-- ERROR:  cannot insert into view "screenings_details"
-- DETAIL:  Views that do not select from a single table or view are not automatically updatable.
-- HINT:  To enable inserting into the view, provide an INSTEAD OF INSERT trigger or an unconditional ON INSERT DO INSTEAD rule.

-- 6.2. WITH CHECK OPTION
CREATE OR REPLACE VIEW movies_family AS
SELECT id, title, genre, duration_min, age_rating, year
FROM movies
WHERE age_rating <= 12
WITH CHECK OPTION;

-- Рядок, що відповідає умові (age_rating <= 12): проходить
INSERT INTO movies_family (title, genre, duration_min, age_rating, year)
VALUES ('Дозволений фільм', 'Комедія', 92, 6, 2026);

-- Рядок, що не відповідає умові (age_rating = 18): відхиляється
INSERT INTO movies_family (title, genre, duration_min, age_rating, year)
VALUES ('Фільм для дорослих', 'Трилер', 110, 18, 2026);
-- ERROR:  new row violates check option for view "movies_family"
-- DETAIL:  Failing row contains (..., Фільм для дорослих, Трилер, 110, 18, 2026).
