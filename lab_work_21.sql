-- Практична робота 21
-- Тема: Написання функцій у PostgreSQL (PL/pgSQL)
-- Варіант 3: Кінотеатр
-- Vlad Panasiuk, IT31
-- База: cinema_db (таблиці movies, halls, screenings)

-- Завдання 1. Скалярна функція з обчисленням
-- Ціна квитка з ПДВ 20% (аналог згенерованого стовпця price_with_vat, але як функція).
CREATE OR REPLACE FUNCTION ticket_with_vat(p_price REAL)
RETURNS REAL AS $$
BEGIN
    RETURN p_price * 1.2;
END;
$$ LANGUAGE plpgsql;

SELECT id, ticket_price, ticket_with_vat(ticket_price) AS price_with_vat
FROM screenings
ORDER BY id;
-- очікується: 200 -> 240, 180 -> 216, 120 -> 144 (і ще один рядок, доданий у Практиці 19)

-- Завдання 2. Скалярна функція з умовною логікою
-- Категорія фільму за тривалістю (хвилини):
--   NULL      -> 'невідомо'
--   < 90      -> 'короткий'
--   90..120   -> 'стандартний'
--   > 120     -> 'довгий'
CREATE OR REPLACE FUNCTION movie_length_category(p_minutes INTEGER)
RETURNS TEXT AS $$
BEGIN
    IF p_minutes IS NULL THEN
        RETURN 'невідомо';
    ELSIF p_minutes < 90 THEN
        RETURN 'короткий';
    ELSIF p_minutes <= 120 THEN
        RETURN 'стандартний';
    ELSE
        RETURN 'довгий';
    END IF;
END;
$$ LANGUAGE plpgsql;

SELECT title, duration_min, movie_length_category(duration_min) AS category
FROM movies
ORDER BY id;

-- Перевірка меж і NULL:
SELECT d AS minutes, movie_length_category(d) AS category
FROM unnest(ARRAY[NULL, 0, 89, 90, 120, 121]::INTEGER[]) AS t(d);
-- очікується: NULL -> невідомо, 0 -> короткий, 89 -> короткий,
--             90 -> стандартний, 120 -> стандартний, 121 -> довгий

-- Завдання 3. Функція, що повертає таблицю
CREATE OR REPLACE FUNCTION movies_by_genre(p_genre TEXT)
RETURNS TABLE(id INTEGER, title TEXT, duration_min INTEGER) AS $$
BEGIN
    RETURN QUERY
    SELECT m.id, m.title, m.duration_min
    FROM movies m
    WHERE m.genre = p_genre;
END;
$$ LANGUAGE plpgsql;

SELECT * FROM movies_by_genre('драма');

-- Порівняння з прямим запитом (результат має збігатися):
SELECT id, title, duration_min FROM movies WHERE genre = 'драма';

-- Завдання 4. Свідома помилка: COMMIT у функції
-- Саме створення функції проходить успішно:
CREATE OR REPLACE FUNCTION bad_commit()
RETURNS VOID AS $$
BEGIN
    PERFORM 1;
    COMMIT;
END;
$$ LANGUAGE plpgsql;

-- Помилка виникає під час виклику:
SELECT bad_commit();
-- Точний текст помилки (звірити з pgAdmin):
-- ERROR:  invalid transaction termination
-- CONTEXT:  PL/pgSQL function bad_commit() line 4 at COMMIT

-- Завдання 5. Функція в WHERE
-- З функцією:
SELECT id, title, duration_min
FROM movies
WHERE movie_length_category(duration_min) = 'довгий';

-- Те саме, розгорнуте через CASE:
SELECT id, title, duration_min
FROM movies
WHERE CASE
          WHEN duration_min IS NULL THEN 'невідомо'
          WHEN duration_min < 90 THEN 'короткий'
          WHEN duration_min <= 120 THEN 'стандартний'
          ELSE 'довгий'
      END = 'довгий';

-- Завдання 6. Точний збіг типів у RETURN QUERY
-- 6.1. Помилкова версія: COUNT(*) повертає BIGINT, а колонка оголошена INTEGER
CREATE OR REPLACE FUNCTION genre_summary_bad()
RETURNS TABLE(genre TEXT, movie_count INTEGER) AS $$
BEGIN
    RETURN QUERY
    SELECT m.genre, COUNT(*)
    FROM movies m
    GROUP BY m.genre;
END;
$$ LANGUAGE plpgsql;

SELECT * FROM genre_summary_bad();
-- Очікувана помилка (звірити з pgAdmin):
-- ERROR:  structure of query does not match function result type
-- DETAIL:  Returned type bigint at ordinal position 2, but expected integer in column 2.
-- CONTEXT:  PL/pgSQL function genre_summary_bad() line 3 at RETURN QUERY

-- 6.2. Виправлення 1: приведення типу в запиті
CREATE OR REPLACE FUNCTION genre_summary_cast()
RETURNS TABLE(genre TEXT, movie_count INTEGER) AS $$
BEGIN
    RETURN QUERY
    SELECT m.genre, COUNT(*)::INTEGER
    FROM movies m
    GROUP BY m.genre;
END;
$$ LANGUAGE plpgsql;

SELECT * FROM genre_summary_cast() ORDER BY genre;

-- 6.3. Виправлення 2: тип BIGINT в оголошенні
CREATE OR REPLACE FUNCTION genre_summary_bigint()
RETURNS TABLE(genre TEXT, movie_count BIGINT) AS $$
BEGIN
    RETURN QUERY
    SELECT m.genre, COUNT(*)
    FROM movies m
    GROUP BY m.genre;
END;
$$ LANGUAGE plpgsql;

SELECT * FROM genre_summary_bigint() ORDER BY genre;

-- 6.4. Перевірка типів інших колонок
-- ticket_price має тип REAL, id має тип INTEGER, title/genre мають тип TEXT: типи збігаються.
CREATE OR REPLACE FUNCTION screenings_prices()
RETURNS TABLE(id INTEGER, ticket_price REAL) AS $$
BEGIN
    RETURN QUERY
    SELECT s.id, s.ticket_price FROM screenings s;
END;
$$ LANGUAGE plpgsql;

SELECT * FROM screenings_prices();   -- працює без помилок

-- AVG(REAL) повертає DOUBLE PRECISION, тому оголошення REAL знову дасть помилку:
CREATE OR REPLACE FUNCTION avg_price_bad()
RETURNS TABLE(hall_id INTEGER, avg_price REAL) AS $$
BEGIN
    RETURN QUERY
    SELECT s.hall_id, AVG(s.ticket_price)
    FROM screenings s
    GROUP BY s.hall_id;
END;
$$ LANGUAGE plpgsql;

SELECT * FROM avg_price_bad();
-- Очікувана помилка (звірити з pgAdmin):
-- ERROR:  structure of query does not match function result type
-- DETAIL:  Returned type double precision at ordinal position 2, but expected real in column 2.
