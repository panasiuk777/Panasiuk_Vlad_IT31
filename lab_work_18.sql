
-- Практична робота 18
-- Тема: Згенеровані стовпці у SQLite
-- Варіант 3: Кінотеатр
-- Vlad Panasiuk, IT31

-- Завдання 1. Похідне числове значення
ALTER TABLE screenings
ADD COLUMN price_with_vat REAL
GENERATED ALWAYS AS (ticket_price * 1.2) VIRTUAL;

SELECT id, ticket_price, price_with_vat
FROM screenings;

-- Завдання 2. Похідний логічний прапорець
ALTER TABLE movie_watchlist
ADD COLUMN is_planned INTEGER
GENERATED ALWAYS AS (status = 'planned') VIRTUAL;

SELECT id, status, is_planned
FROM movie_watchlist;

-- Завдання 3. Спроба прямого запису (очікувана помилка)
-- UPDATE screenings
-- SET price_with_vat = 1
-- WHERE id = 1;

-- Точна помилка:
-- cannot UPDATE generated column "price_with_vat"

-- Завдання 4. Автоматичний перерахунок
SELECT id, ticket_price, price_with_vat
FROM screenings
WHERE id = 1;

UPDATE screenings
SET ticket_price = 200
WHERE id = 1;

SELECT id, ticket_price, price_with_vat
FROM screenings
WHERE id = 1;

-- Завдання 5. WHERE за згенерованим стовпцем
SELECT id, ticket_price, price_with_vat
FROM screenings
WHERE price_with_vat > 150;
