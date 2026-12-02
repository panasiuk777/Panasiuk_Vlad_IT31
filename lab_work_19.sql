-- Практична робота 19
-- Тема: Створення бази даних у PostgreSQL (pgAdmin)
-- Варіант 3: Кінотеатр
-- Vlad Panasiuk, IT31

-- Завдання 1. Створення бази даних
-- (виконується в pgAdmin: правий клік на Databases -> Create -> Database)
-- Назва бази: cinema_db
-- Далі Query Tool відкривається саме на cinema_db.
-- CREATE DATABASE cinema_db;   -- еквівалент командою (виконувати, підключившись до postgres)

-- Завдання 2. Переклад трьох CREATE TABLE (SQLite -> PostgreSQL)
-- Порядок: спершу обидві таблиці-виміри, потім фактова таблиця.

-- Таблиця-вимір 1
CREATE TABLE movies (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    title TEXT NOT NULL,
    genre TEXT NOT NULL,
    duration_min INTEGER NOT NULL,
    year INTEGER,
    age_rating INTEGER NOT NULL DEFAULT 0 CHECK (age_rating >= 0)
);

-- Таблиця-вимір 2
CREATE TABLE halls (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    capacity INTEGER NOT NULL CHECK (capacity > 0)
);

-- Фактова таблиця
-- price_with_vat з практики 18 оголошено згенерованим так само.
-- У PostgreSQL підтримується лише STORED (VIRTUAL недоступний).
CREATE TABLE screenings (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    movie_id INTEGER NOT NULL,
    hall_id INTEGER NOT NULL,
    screening_date TEXT NOT NULL,
    start_time TEXT NOT NULL,
    ticket_price REAL NOT NULL,
    price_with_vat REAL GENERATED ALWAYS AS (ticket_price * 1.2) STORED,
    FOREIGN KEY (movie_id) REFERENCES movies(id) ON DELETE RESTRICT,
    FOREIGN KEY (hall_id) REFERENCES halls(id) ON DELETE RESTRICT
);

CREATE INDEX idx_screenings_movie_id ON screenings(movie_id);
CREATE INDEX idx_screenings_date ON screenings(screening_date);

-- Завдання 3. Перенесення даних
-- Дані з SQLite (з усіма id) перенесено готовими INSERT-ами замість імпорту CSV.
-- OVERRIDING SYSTEM VALUE дозволяє вказати id явно (як це робить імпорт CSV).
-- У movies.age_rating значення виду '16+' (SQLite це дозволяв) записано числом 16,
-- бо в PostgreSQL стовпець INTEGER.
-- Порядок: спершу movies і halls, потім screenings.

INSERT INTO movies (id,title,genre,duration_min,year,age_rating) OVERRIDING SYSTEM VALUE VALUES
  (1, 'Інтерстеллар', 'Фантастика', 169, NULL, 12),
  (2, 'Початок', 'Фантастика', 148, 2010, 16),
  (3, 'Король Лев', 'Мультфільм', 118, 2019, 0),
  (4, 'Тестовий фільм', 'Драма', 120, 2026, 0),
  (5, 'Нормальний фільм', 'Драма', 100, 2026, 6),
  (6, 'Фільм за замовчуванням', 'Комедія', 90, 2026, 0),
  (7, 'Заборонений', 'драма', 105, 2019, 16),
  (8, 'Памʼять осені', 'драма', 98, 2021, 12),
  (9, 'Мій карабах', 'документальний', 87, 2020, 16),
  (10, 'Додому', 'драма', 110, 2022, 12),
  (11, 'Крути 1918', 'драма', 92, 2019, 16),
  (12, 'Позивний Бандерас', 'драма', 115, 2018, 18),
  (13, 'Мама, я вдома', 'драма', 93, 2021, 16),
  (14, 'Спіймати кайфа', 'комедія', 101, 2022, 18),
  (15, 'Люксембург, Люксембург', 'комедія', 108, 2022, 16),
  (16, 'Стоп-Земля', 'драма', 122, 2021, 12),
  (17, 'Довбуш', 'пригоди', 125, 2023, 16),
  (18, 'Віддана', 'драма', 125, 2020, 16),
  (19, 'Носоріг', 'драма', 101, 2021, 18),
  (21, 'Мої думки тихі', 'комедія', 104, 2019, 16),
  (22, 'Скажене весілля', 'комедія', 95, 2018, 12);

INSERT INTO halls (id,name,capacity) OVERRIDING SYSTEM VALUE VALUES
  (1, 'Зал 1', 100),
  (2, 'Зал 2', 80),
  (3, 'VIP зал', 40);

INSERT INTO screenings (id,movie_id,hall_id,screening_date,start_time,ticket_price) OVERRIDING SYSTEM VALUE VALUES
  (1, 1, 1, '2026-10-01', '18:00', 200.0),
  (2, 2, 2, '2026-10-01', '20:00', 180.0),
  (3, 3, 1, '2026-10-02', '15:00', 120.0);

-- Завдання 4. Виправлення лічильника id
SELECT setval(pg_get_serial_sequence('movies', 'id'), (SELECT MAX(id) FROM movies));
SELECT setval(pg_get_serial_sequence('halls', 'id'), (SELECT MAX(id) FROM halls));
SELECT setval(pg_get_serial_sequence('screenings', 'id'), (SELECT MAX(id) FROM screenings));

-- Перевірочні INSERT без явного id
INSERT INTO movies (title, genre, duration_min, year, age_rating)
VALUES ('Тестовий фільм', 'Драма', 100, 2026, 12);

INSERT INTO halls (name, capacity)
VALUES ('Тестовий зал', 50);

INSERT INTO screenings (movie_id, hall_id, screening_date, start_time, ticket_price)
VALUES (1, 1, '2026-12-01', '19:00', 150);

-- Очікується: нові id = 23, 4, 4 (нумерація продовжується, а не повторює 1, 2, 3...)
SELECT id, title FROM movies ORDER BY id DESC LIMIT 1;
SELECT id, name FROM halls ORDER BY id DESC LIMIT 1;
SELECT id, ticket_price, price_with_vat FROM screenings ORDER BY id DESC LIMIT 1;

-- Завдання 5. Перевірка цілісності перенесення
SELECT COUNT(*) FROM movies;       -- PostgreSQL
SELECT COUNT(*) FROM halls;
SELECT COUNT(*) FROM screenings;

-- Підтвердження збігу (SQLite до перенесення + 1 тестовий рядок = PostgreSQL):
-- movies:     SQLite 21, PostgreSQL 22 (21 + 1 тестовий) -> збігається
-- halls:      SQLite 3,  PostgreSQL 4  (3 + 1 тестовий)  -> збігається
-- screenings: SQLite 3,  PostgreSQL 4  (3 + 1 тестовий)  -> збігається

-- Свідома помилка: зовнішній ключ, якого немає в movies
INSERT INTO screenings (movie_id, hall_id, screening_date, start_time, ticket_price)
VALUES (9999, 1, '2026-12-02', '20:00', 150);

-- Точний текст помилки PostgreSQL:
-- ERROR:  insert or update on table "screenings" violates foreign key constraint "screenings_movie_id_fkey"
-- DETAIL:  Key (movie_id)=(9999) is not present in table "movies".
