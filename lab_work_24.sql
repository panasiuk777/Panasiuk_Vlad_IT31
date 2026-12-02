-- Практична робота 24
-- Тема: Реалізація тригерів
-- Варіант 3: Кінотеатр
-- Vlad Panasiuk, IT31
-- База: cinema_db. Основна таблиця: screenings (журналюємо зміни ticket_price).

-- Завдання 1. Таблиця журналу
CREATE TABLE screening_log (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    screening_id INTEGER,
    action TEXT,
    old_price REAL,
    new_price REAL,
    logged_at TIMESTAMP DEFAULT now()
);

-- Завдання 2. AFTER-тригер для журналу змін
CREATE OR REPLACE FUNCTION log_price_change() RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO screening_log (screening_id, action, old_price, new_price)
        VALUES (NEW.id, 'INSERT', NULL, NEW.ticket_price);
    ELSIF TG_OP = 'UPDATE' THEN
        IF OLD.ticket_price IS DISTINCT FROM NEW.ticket_price THEN
            INSERT INTO screening_log (screening_id, action, old_price, new_price)
            VALUES (NEW.id, 'UPDATE', OLD.ticket_price, NEW.ticket_price);
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_log_price
AFTER INSERT OR UPDATE ON screenings
FOR EACH ROW
EXECUTE FUNCTION log_price_change();

-- Перевірка: INSERT і UPDATE над основною таблицею
SELECT COUNT(*) FROM screening_log;   -- 0

INSERT INTO screenings (movie_id, hall_id, screening_date, start_time, ticket_price)
VALUES (1, 2, '2027-02-01', '19:00', 160);

UPDATE screenings
SET ticket_price = 170
WHERE screening_date = '2027-02-01' AND start_time = '19:00' AND hall_id = 2;

SELECT * FROM screening_log ORDER BY id;
-- очікується 2 записи: INSERT (NULL -> 160) і UPDATE (160 -> 170), створені автоматично

-- Завдання 3. BEFORE-тригер для перевірки
-- Бізнес-умова: ціна квитка має бути додатною.
CREATE OR REPLACE FUNCTION check_screening_price() RETURNS TRIGGER AS $$
BEGIN
    IF NEW.ticket_price <= 0 THEN
        RAISE EXCEPTION 'Ціна квитка має бути додатною, отримано %', NEW.ticket_price;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_check_price
BEFORE INSERT OR UPDATE ON screenings
FOR EACH ROW
EXECUTE FUNCTION check_screening_price();

-- Завдання 4. Перевірка блокування
SELECT id, ticket_price FROM screenings WHERE id = 1;   -- запам'ятати ціну (очікується 200)

UPDATE screenings SET ticket_price = -10 WHERE id = 1;
-- Очікувана помилка (звірити з pgAdmin):
-- ERROR:  Ціна квитка має бути додатною, отримано -10
-- CONTEXT:  PL/pgSQL function check_screening_price() line 4 at RAISE

SELECT id, ticket_price FROM screenings WHERE id = 1;   -- ціна не змінилась

INSERT INTO screenings (movie_id, hall_id, screening_date, start_time, ticket_price)
VALUES (1, 1, '2027-03-01', '10:00', -5);
-- ERROR:  Ціна квитка має бути додатною, отримано -5

SELECT COUNT(*) FROM screenings WHERE screening_date = '2027-03-01';   -- 0, рядок не потрапив

-- Завдання 5. Підсумкова перевірка обох тригерів разом
SELECT COUNT(*) FROM screening_log;                       -- ДО: 2

-- 5.1. Успішна зміна: проходить BEFORE-тригер і потрапляє в журнал AFTER-тригером
UPDATE screenings SET ticket_price = 220 WHERE id = 1;

SELECT COUNT(*) FROM screening_log;                       -- 3
SELECT * FROM screening_log ORDER BY id DESC LIMIT 1;     -- id 1: UPDATE, 200 -> 220

-- 5.2. Неуспішна спроба: блокується BEFORE-тригером, у журнал не потрапляє
UPDATE screenings SET ticket_price = 0 WHERE id = 1;
-- ERROR:  Ціна квитка має бути додатною, отримано 0

SELECT COUNT(*) FROM screening_log;                       -- усе ще 3
SELECT id, ticket_price FROM screenings WHERE id = 1;     -- 220, нуль не записано

-- Підсумковий звіт одним запитом:
SELECT
    (SELECT ticket_price FROM screenings WHERE id = 1) AS current_price,
    (SELECT COUNT(*) FROM screening_log WHERE new_price = 220) AS logged_success,
    (SELECT COUNT(*) FROM screening_log WHERE new_price <= 0) AS logged_blocked;
-- очікується: 220 | 1 | 0
