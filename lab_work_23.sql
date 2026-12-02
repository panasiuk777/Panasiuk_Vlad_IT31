-- Практична робота 23
-- Тема: Транзакції та обробка помилок у процедурах PostgreSQL
-- Варіант 3: Кінотеатр
-- Vlad Panasiuk, IT31
-- База: cinema_db
--
-- Увага: у базі PostgreSQL з Практики 19 немає таблиці tickets (було перенесено лише
-- movies, halls, screenings), тому для операції «Продаж квитка» її створено нижче.

-- Підготовка: таблиця проданих квитків
CREATE TABLE tickets (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    screening_id INTEGER NOT NULL,
    seat_number INTEGER NOT NULL CHECK (seat_number > 0),
    price REAL NOT NULL,
    sale_date DATE NOT NULL DEFAULT CURRENT_DATE,
    FOREIGN KEY (screening_id) REFERENCES screenings(id),
    UNIQUE (screening_id, seat_number)
);

-- Завдання 1. Процедура бізнес-операції з перевірками
-- Правила: ціна > 0, фільм існує, місце на цей сеанс ще не продане.
CREATE OR REPLACE PROCEDURE sell_ticket(
    p_movie_id INTEGER,
    p_screening_id INTEGER,
    p_seat_number INTEGER,
    p_ticket_price REAL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_title TEXT;
BEGIN
    IF p_ticket_price IS NULL OR p_ticket_price <= 0 THEN
        RAISE EXCEPTION 'Ціна квитка має бути додатною, отримано %', p_ticket_price;
    END IF;

    IF p_seat_number IS NULL OR p_seat_number <= 0 THEN
        RAISE EXCEPTION 'Номер місця має бути додатним, отримано %', p_seat_number;
    END IF;

    SELECT title INTO v_title FROM movies WHERE id = p_movie_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Фільму з id % не існує', p_movie_id;
    END IF;

    IF EXISTS (SELECT 1 FROM tickets
               WHERE screening_id = p_screening_id AND seat_number = p_seat_number) THEN
        RAISE EXCEPTION 'Місце % на сеанс % уже продане', p_seat_number, p_screening_id;
    END IF;

    INSERT INTO tickets (screening_id, seat_number, price)
    VALUES (p_screening_id, p_seat_number, p_ticket_price);

    RAISE NOTICE 'Продано квиток на «%»: сеанс %, місце %, ціна %',
        v_title, p_screening_id, p_seat_number, p_ticket_price;
END;
$$;

SELECT COUNT(*) FROM tickets;                       -- 0

-- 1.1. Успішний виклик
CALL sell_ticket(1, 1, 5, 150);
SELECT COUNT(*) FROM tickets;                       -- 1
SELECT * FROM tickets;

-- 1.2. Порушення правила: місце вже продане
CALL sell_ticket(1, 1, 5, 150);
-- ERROR:  Місце 5 на сеанс 1 уже продане
SELECT COUNT(*) FROM tickets;                       -- 1 (без змін)

-- 1.3. Порушення правила: фільму не існує
CALL sell_ticket(999, 1, 7, 150);
-- ERROR:  Фільму з id 999 не існує
SELECT COUNT(*) FROM tickets;                       -- 1 (без змін)

-- 1.4. Порушення правила: ціна нульова
CALL sell_ticket(1, 1, 8, 0);
-- ERROR:  Ціна квитка має бути додатною, отримано 0
SELECT COUNT(*) FROM tickets;                       -- 1 (без змін)

-- Завдання 2. Зрозуміле повідомлення замість системної помилки
-- Сеанс процедура явно не перевіряє, тому помилку дасть зовнішній ключ.
CALL sell_ticket(1, 9999, 10, 150);
-- Очікувана системна помилка (звірити з pgAdmin):
-- ERROR:  insert or update on table "tickets" violates foreign key constraint "tickets_screening_id_fkey"
-- DETAIL:  Key (screening_id)=(9999) is not present in table "screenings".

-- Версія з блоком EXCEPTION:
CREATE OR REPLACE PROCEDURE sell_ticket(
    p_movie_id INTEGER,
    p_screening_id INTEGER,
    p_seat_number INTEGER,
    p_ticket_price REAL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_title TEXT;
BEGIN
    IF p_ticket_price IS NULL OR p_ticket_price <= 0 THEN
        RAISE EXCEPTION 'Ціна квитка має бути додатною, отримано %', p_ticket_price;
    END IF;

    IF p_seat_number IS NULL OR p_seat_number <= 0 THEN
        RAISE EXCEPTION 'Номер місця має бути додатним, отримано %', p_seat_number;
    END IF;

    SELECT title INTO v_title FROM movies WHERE id = p_movie_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Фільму з id % не існує', p_movie_id;
    END IF;

    IF EXISTS (SELECT 1 FROM tickets
               WHERE screening_id = p_screening_id AND seat_number = p_seat_number) THEN
        RAISE EXCEPTION 'Місце % на сеанс % уже продане', p_seat_number, p_screening_id;
    END IF;

    BEGIN
        INSERT INTO tickets (screening_id, seat_number, price)
        VALUES (p_screening_id, p_seat_number, p_ticket_price);
    EXCEPTION
        WHEN foreign_key_violation THEN
            RAISE EXCEPTION 'Сеансу з id % не існує', p_screening_id;
    END;

    RAISE NOTICE 'Продано квиток на «%»: сеанс %, місце %, ціна %',
        v_title, p_screening_id, p_seat_number, p_ticket_price;
END;
$$;

CALL sell_ticket(1, 9999, 10, 150);
-- ERROR:  Сеансу з id 9999 не існує
SELECT COUNT(*) FROM tickets;                       -- 1 (без змін)

-- Завдання 3. Порційна обробка з COMMIT
-- Подовжуємо тривалість фільмів до 130 хв на p_minutes хвилин, рядок за рядком,
-- COMMIT після кожного рядка. Межа p_max: нова тривалість не може її перевищувати.
-- (Фільми довші за 130 хв, тобто id 1 і 2, в обробку не беруться.)
CREATE OR REPLACE PROCEDURE extend_durations(p_minutes INTEGER, p_max INTEGER)
LANGUAGE plpgsql
AS $$
DECLARE
    r RECORD;
    v_new INTEGER;
BEGIN
    FOR r IN SELECT id, duration_min FROM movies
             WHERE duration_min <= 130
             ORDER BY id LOOP
        v_new := r.duration_min + p_minutes;
        IF v_new > p_max THEN
            RAISE EXCEPTION 'Тривалість фільму % перевищила б межу: %', r.id, v_new;
        END IF;
        UPDATE movies SET duration_min = v_new WHERE id = r.id;
        COMMIT;
    END LOOP;
END;
$$;

-- Значення ДО виклику:
SELECT id, duration_min FROM movies WHERE id BETWEEN 3 AND 18 ORDER BY id;

-- ВИКЛИК ВИКОНУВАТИ ОКРЕМО (виділити лише цей рядок і натиснути F5):
CALL extend_durations(5, 126);
-- ERROR:  Тривалість фільму 16 перевищила б межу: 127

-- Значення ПІСЛЯ виклику:
SELECT id, duration_min FROM movies WHERE id BETWEEN 3 AND 18 ORDER BY id;
-- очікується: id 3..15 збільшилися на 5 (зафіксовано), id 16 і далі без змін

-- Завдання 4. Дві пастки керування транзакціями
-- (а) CALL усередині явної транзакції
BEGIN;
CALL extend_durations(5, 1000);
-- ERROR:  invalid transaction termination
-- CONTEXT:  PL/pgSQL function extend_durations(integer,integer) line 13 at COMMIT
ROLLBACK;

SELECT id, duration_min FROM movies WHERE id BETWEEN 3 AND 18 ORDER BY id;  -- значення не змінились

-- (б) COMMIT усередині блоку з EXCEPTION (тимчасова версія sell_ticket)
CREATE OR REPLACE PROCEDURE sell_ticket(
    p_movie_id INTEGER,
    p_screening_id INTEGER,
    p_seat_number INTEGER,
    p_ticket_price REAL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_title TEXT;
BEGIN
    IF p_ticket_price IS NULL OR p_ticket_price <= 0 THEN
        RAISE EXCEPTION 'Ціна квитка має бути додатною, отримано %', p_ticket_price;
    END IF;

    IF p_seat_number IS NULL OR p_seat_number <= 0 THEN
        RAISE EXCEPTION 'Номер місця має бути додатним, отримано %', p_seat_number;
    END IF;

    SELECT title INTO v_title FROM movies WHERE id = p_movie_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Фільму з id % не існує', p_movie_id;
    END IF;

    IF EXISTS (SELECT 1 FROM tickets
               WHERE screening_id = p_screening_id AND seat_number = p_seat_number) THEN
        RAISE EXCEPTION 'Місце % на сеанс % уже продане', p_seat_number, p_screening_id;
    END IF;

    BEGIN
        INSERT INTO tickets (screening_id, seat_number, price)
        VALUES (p_screening_id, p_seat_number, p_ticket_price);
        COMMIT;   -- тимчасово, для демонстрації помилки
    EXCEPTION
        WHEN foreign_key_violation THEN
            RAISE EXCEPTION 'Сеансу з id % не існує', p_screening_id;
    END;

    RAISE NOTICE 'Продано квиток на «%»: сеанс %, місце %, ціна %',
        v_title, p_screening_id, p_seat_number, p_ticket_price;
END;
$$;

-- ВИКЛИК ВИКОНУВАТИ ОКРЕМО, з коректними даними:
CALL sell_ticket(1, 1, 6, 150);
-- Очікувана помилка (звірити з pgAdmin):
-- ERROR:  cannot commit while a subtransaction is active

-- Повернення процедури до робочого стану (версія із Завдання 2, без COMMIT):
CREATE OR REPLACE PROCEDURE sell_ticket(
    p_movie_id INTEGER,
    p_screening_id INTEGER,
    p_seat_number INTEGER,
    p_ticket_price REAL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_title TEXT;
BEGIN
    IF p_ticket_price IS NULL OR p_ticket_price <= 0 THEN
        RAISE EXCEPTION 'Ціна квитка має бути додатною, отримано %', p_ticket_price;
    END IF;

    IF p_seat_number IS NULL OR p_seat_number <= 0 THEN
        RAISE EXCEPTION 'Номер місця має бути додатним, отримано %', p_seat_number;
    END IF;

    SELECT title INTO v_title FROM movies WHERE id = p_movie_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Фільму з id % не існує', p_movie_id;
    END IF;

    IF EXISTS (SELECT 1 FROM tickets
               WHERE screening_id = p_screening_id AND seat_number = p_seat_number) THEN
        RAISE EXCEPTION 'Місце % на сеанс % уже продане', p_seat_number, p_screening_id;
    END IF;

    BEGIN
        INSERT INTO tickets (screening_id, seat_number, price)
        VALUES (p_screening_id, p_seat_number, p_ticket_price);
    EXCEPTION
        WHEN foreign_key_violation THEN
            RAISE EXCEPTION 'Сеансу з id % не існує', p_screening_id;
    END;

    RAISE NOTICE 'Продано квиток на «%»: сеанс %, місце %, ціна %',
        v_title, p_screening_id, p_seat_number, p_ticket_price;
END;
$$;

SELECT COUNT(*) FROM tickets;                       -- 1 (місце 6 не продано, помилка скасувала INSERT)

-- Завдання 5 (додаткове). Із COMMIT і без нього
-- Повернення значень, змінених у Завданні 3 (id 3..15 було збільшено на 5):
UPDATE movies SET duration_min = duration_min - 5 WHERE id BETWEEN 3 AND 15;

SELECT id, duration_min FROM movies WHERE id BETWEEN 3 AND 18 ORDER BY id;   -- значення як до Завдання 3

CREATE OR REPLACE PROCEDURE extend_durations(p_minutes INTEGER, p_max INTEGER)
LANGUAGE plpgsql
AS $$
DECLARE
    r RECORD;
    v_new INTEGER;
BEGIN
    FOR r IN SELECT id, duration_min FROM movies
             WHERE duration_min <= 130
             ORDER BY id LOOP
        v_new := r.duration_min + p_minutes;
        IF v_new > p_max THEN
            RAISE EXCEPTION 'Тривалість фільму % перевищила б межу: %', r.id, v_new;
        END IF;
        UPDATE movies SET duration_min = v_new WHERE id = r.id;
    END LOOP;
END;
$$;

CALL extend_durations(5, 126);
-- ERROR:  Тривалість фільму 16 перевищила б межу: 127

SELECT id, duration_min FROM movies WHERE id BETWEEN 3 AND 18 ORDER BY id;   -- жоден рядок не змінився
