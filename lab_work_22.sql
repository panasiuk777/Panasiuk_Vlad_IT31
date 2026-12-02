-- Практична робота 22
-- Тема: Створення процедур у PostgreSQL
-- Варіант 3: Кінотеатр
-- Vlad Panasiuk, IT31
-- База: cinema_db (таблиці movies, halls, screenings)
--
-- Атомарна пара змін: призначити новий сеанс і, якщо у фільму ще не вказано рік
-- випуску, виставити його за роком першого показу.
--   1) INSERT у фактову таблицю screenings
--   2) UPDATE пов'язаного рядка таблиці movies

-- Завдання 1. Процедура для атомарної пари
CREATE PROCEDURE schedule_screening(
    p_movie_id INTEGER,
    p_hall_id INTEGER,
    p_screening_date TEXT,
    p_start_time TEXT,
    p_ticket_price REAL
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO screenings (movie_id, hall_id, screening_date, start_time, ticket_price)
    VALUES (p_movie_id, p_hall_id, p_screening_date, p_start_time, p_ticket_price);

    UPDATE movies
    SET year = EXTRACT(YEAR FROM p_screening_date::DATE)::INTEGER
    WHERE id = p_movie_id AND year IS NULL;
END;
$$;

-- Стан ДО виклику (у фільму id = 1 рік NULL):
SELECT id, title, year FROM movies WHERE id = 1;
SELECT COUNT(*) FROM screenings;                 -- очікується 4

CALL schedule_screening(1, 1, '2026-12-20', '18:00', 150);

-- Стан ПІСЛЯ виклику:
SELECT id, title, year FROM movies WHERE id = 1; -- очікується year = 2026
SELECT COUNT(*) FROM screenings;                 -- очікується 5
SELECT * FROM screenings ORDER BY id DESC LIMIT 1;

-- Завдання 2. Свідомі помилки виклику
-- 2.1. Виклик через SELECT замість CALL:
SELECT schedule_screening(1, 1, '2026-12-20', '18:00', 150);
-- Очікувана помилка (звірити з pgAdmin):
-- ERROR:  schedule_screening(integer, integer, unknown, unknown, integer) is a procedure
-- HINT:  To call a procedure, use CALL.

-- 2.2. CALL з меншою кількістю аргументів:
CALL schedule_screening(1, 1, '2026-12-20', '18:00');
-- Очікувана помилка (звірити з pgAdmin):
-- ERROR:  procedure schedule_screening(integer, integer, unknown, unknown) does not exist
-- HINT:  No procedure matches the given name and argument types. You might need to add explicit type casts.

-- Завдання 3. Перевірка вхідних даних
CREATE OR REPLACE PROCEDURE schedule_screening(
    p_movie_id INTEGER,
    p_hall_id INTEGER,
    p_screening_date TEXT,
    p_start_time TEXT,
    p_ticket_price REAL
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_ticket_price IS NULL OR p_ticket_price <= 0 THEN
        RAISE EXCEPTION 'Ціна квитка має бути додатною (фільм %, отримано %)',
            p_movie_id, p_ticket_price;
    END IF;

    IF p_start_time IS NULL OR trim(p_start_time) = '' THEN
        RAISE EXCEPTION 'Час початку не може бути порожнім (фільм %)', p_movie_id;
    END IF;

    INSERT INTO screenings (movie_id, hall_id, screening_date, start_time, ticket_price)
    VALUES (p_movie_id, p_hall_id, p_screening_date, p_start_time, p_ticket_price);

    UPDATE movies
    SET year = EXTRACT(YEAR FROM p_screening_date::DATE)::INTEGER
    WHERE id = p_movie_id AND year IS NULL;
END;
$$;

-- Тестовий фільм з порожнім роком (щоб було видно, що UPDATE не виконався):
INSERT INTO movies (title, genre, duration_min, age_rating)
VALUES ('Тест процедури', 'Драма', 100, 0);

SELECT id, title, year FROM movies WHERE title = 'Тест процедури';   -- year = NULL
SELECT COUNT(*) FROM screenings;                                      -- запам'ятати число (очікується 5)

-- 3.1. Некоректні дані (ціна від'ємна): помилка
CALL schedule_screening(
    (SELECT id FROM movies WHERE title = 'Тест процедури'),
    1, '2027-01-10', '18:00', -50);
-- Очікувана помилка (id фільму може відрізнятися):
-- ERROR:  Ціна квитка має бути додатною (фільм ..., отримано -50)
-- CONTEXT:  PL/pgSQL function schedule_screening(integer,integer,text,text,real) line 4 at RAISE

-- Після помилки жодна таблиця не змінилась:
SELECT id, title, year FROM movies WHERE title = 'Тест процедури';   -- year лишився NULL
SELECT COUNT(*) FROM screenings;                                      -- те саме число (5)

-- 3.2. Коректні дані: успіх
CALL schedule_screening(
    (SELECT id FROM movies WHERE title = 'Тест процедури'),
    1, '2027-01-10', '18:00', 150);

SELECT id, title, year FROM movies WHERE title = 'Тест процедури';   -- year = 2027
SELECT COUNT(*) FROM screenings;                                      -- 6

-- Завдання 4. OUT-параметр
-- Нова назва, бо додати OUT-параметр до наявної процедури CREATE OR REPLACE не дозволяє.
CREATE PROCEDURE schedule_screening_ret(
    p_movie_id INTEGER,
    p_hall_id INTEGER,
    p_screening_date TEXT,
    p_start_time TEXT,
    p_ticket_price REAL,
    OUT p_screening_id INTEGER
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_ticket_price IS NULL OR p_ticket_price <= 0 THEN
        RAISE EXCEPTION 'Ціна квитка має бути додатною (фільм %, отримано %)',
            p_movie_id, p_ticket_price;
    END IF;

    INSERT INTO screenings (movie_id, hall_id, screening_date, start_time, ticket_price)
    VALUES (p_movie_id, p_hall_id, p_screening_date, p_start_time, p_ticket_price)
    RETURNING id INTO p_screening_id;

    UPDATE movies
    SET year = EXTRACT(YEAR FROM p_screening_date::DATE)::INTEGER
    WHERE id = p_movie_id AND year IS NULL;
END;
$$;

-- NULL на місці OUT-параметра:
CALL schedule_screening_ret(2, 1, '2027-01-15', '20:00', 180, NULL);

-- Порівняння з останнім id (значення мають збігатися):
SELECT MAX(id) FROM screenings;

-- Режими параметрів (psql: \df; pgAdmin: Schemas -> public -> Procedures).
-- Очікується:
--   schedule_screening      | IN p_movie_id integer, IN p_hall_id integer, IN p_screening_date text,
--                             IN p_start_time text, IN p_ticket_price real                      | proc
--   schedule_screening_ret  | IN p_movie_id integer, IN p_hall_id integer, IN p_screening_date text,
--                             IN p_start_time text, IN p_ticket_price real,
--                             OUT p_screening_id integer                                        | proc
