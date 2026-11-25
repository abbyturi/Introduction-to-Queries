-- ALY 6420 | Lab 7: Complex Data Types 

-- Part A
SELECT table_name, column_name, data_type, udt_name
FROM information_schema.columns
WHERE table_schema = 'public'
  AND data_type IN ('jsonb', 'json', 'ARRAY')
ORDER BY table_name, column_name;
/* 
 table_name           | column_name   | data_type | udt_name
 customer_sales       | customer_json | jsonb     | jsonb
 customer_sales_copy  | customer_json | jsonb     | jsonb
 
*/

-- Q1

WITH ref_products(product_id, model, specs, category_tags) AS (
    VALUES
    (1, 'X1 Pro',
       '{"category": "EV Scooter", "performance": {"max_speed_kph": 45, "range_km": 60}, "regions": ["Northeast", "Southeast"]}'::jsonb,
       ARRAY['EV', 'Commuter']),
    (2, 'X2 Cargo',
       '{"category": "Cargo", "performance": {"max_speed_kph": 32, "range_km": 80}, "regions": ["Midwest", "Southwest"]}'::jsonb,
       ARRAY['Cargo', 'Commercial']),
    (3, 'X1 Base',
       '{"category": "EV Scooter", "performance": {"max_speed_kph": 40, "range_km": 55}, "regions": ["Northeast", "Northwest"]}'::jsonb,
       ARRAY['EV', 'Budget']),
    (4, 'X3 Pro',
       '{"category": "Cargo", "performance": {"max_speed_kph": 30, "range_km": 90}, "regions": ["Southeast", "Southwest"]}'::jsonb,
       ARRAY['Cargo', 'Pro'])
)
SELECT model, specs ->> 'category' AS category,
       (specs -> 'performance' ->> 'range_km')::numeric AS range_km
FROM ref_products ORDER BY product_id;

-- Actual sqlda analogue (exercise 11.1)
SELECT s.sale ->> 'product_name' AS model,
       c.customer_json ->> 'email' AS customer_email,
       (s.sale ->> 'sales_amount')::numeric AS sales_amount
FROM public.customer_sales c
CROSS JOIN LATERAL jsonb_array_elements(
 CASE WHEN jsonb_typeof(c.customer_json -> 'sales') = 'array'
      THEN c.customer_json -> 'sales' ELSE '[]'::jsonb END
) AS s(sale);
/* ->> returns SQL text, which is appropriate both for a readable label
and for casting the extracted range to numeric. -> preserves JSONB,
including quotes around strings, although JSONB numeric scalars can also
be cast directly to numeric types in PostgreSQL.

Note: check pg_typeof() and distinguish JSON numbers from strings.
PostgreSQL 17 adds JSON_VALUE, but operator syntax is required here.
Expected reference ranges (km): 60, 80, 55, 90 in product ID order. */

-- Q2

WITH ref_products(product_id, model, specs, category_tags) AS (
    VALUES
    (1, 'X1 Pro',
       '{"category": "EV Scooter", "performance": {"max_speed_kph": 45, "range_km": 60}, "regions": ["Northeast", "Southeast"]}'::jsonb,
       ARRAY['EV', 'Commuter']),
    (2, 'X2 Cargo',
       '{"category": "Cargo", "performance": {"max_speed_kph": 32, "range_km": 80}, "regions": ["Midwest", "Southwest"]}'::jsonb,
       ARRAY['Cargo', 'Commercial']),
    (3, 'X1 Base',
       '{"category": "EV Scooter", "performance": {"max_speed_kph": 40, "range_km": 55}, "regions": ["Northeast", "Northwest"]}'::jsonb,
       ARRAY['EV', 'Budget']),
    (4, 'X3 Pro',
       '{"category": "Cargo", "performance": {"max_speed_kph": 30, "range_km": 90}, "regions": ["Southeast", "Southwest"]}'::jsonb,
       ARRAY['Cargo', 'Pro'])
)
SELECT model, specs ->> 'category' AS category,
       (specs -> 'performance' ->> 'max_speed_kph')::numeric AS max_speed_kph,
       ROUND((specs -> 'performance' ->> 'max_speed_kph')::numeric * 0.621, 2) AS max_speed_mph
FROM ref_products ORDER BY product_id;

-- Actual sqlda analogue: first sale in each customer document
SELECT customer_json ->> 'email' AS email,
       customer_json -> 'sales' -> 0 ->> 'product_name' AS model,
       (customer_json -> 'sales' -> 0 ->> 'sales_amount')::numeric AS amount,
       ROUND((customer_json -> 'sales' -> 0 ->> 'sales_amount')::numeric * 0.9, 2) AS illustrative_discounted_amount
FROM public.customer_sales;

/* Chaining -> retains JSONB at intermediate levels and ->> returns text
at the final level; jsonb_extract_path_text accepts the path components
as arguments and returns the same final text. Prefer operators for short
literal paths and the function for longer or parameterized paths.

Note: JSON array indexes start at zero; SQL arrays normally start
at one. PostgreSQL 17 JSON_VALUE offers further path-based scalar extraction.
Expected mph: 27.95, 19.87, 24.84, 18.63.
Index zero means first stored sale, not necessarily earliest by date. */

-- Q3

WITH ref_products(product_id, model, specs, category_tags) AS (
    VALUES
    (1, 'X1 Pro',
       '{"category": "EV Scooter", "performance": {"max_speed_kph": 45, "range_km": 60}, "regions": ["Northeast", "Southeast"]}'::jsonb,
       ARRAY['EV', 'Commuter']),
    (2, 'X2 Cargo',
       '{"category": "Cargo", "performance": {"max_speed_kph": 32, "range_km": 80}, "regions": ["Midwest", "Southwest"]}'::jsonb,
       ARRAY['Cargo', 'Commercial']),
    (3, 'X1 Base',
       '{"category": "EV Scooter", "performance": {"max_speed_kph": 40, "range_km": 55}, "regions": ["Northeast", "Northwest"]}'::jsonb,
       ARRAY['EV', 'Budget']),
    (4, 'X3 Pro',
       '{"category": "Cargo", "performance": {"max_speed_kph": 30, "range_km": 90}, "regions": ["Southeast", "Southwest"]}'::jsonb,
       ARRAY['Cargo', 'Pro'])
)
SELECT p.product_id, p.model, r.region
FROM ref_products p
CROSS JOIN LATERAL jsonb_array_elements_text(
  CASE WHEN jsonb_typeof(p.specs -> 'regions') = 'array'
       THEN p.specs -> 'regions' ELSE '[]'::jsonb END
) AS r(region)
ORDER BY r.region, p.product_id;

WITH ref_products(product_id, model, specs, category_tags) AS (
    VALUES
    (1, 'X1 Pro',
       '{"category": "EV Scooter", "performance": {"max_speed_kph": 45, "range_km": 60}, "regions": ["Northeast", "Southeast"]}'::jsonb,
       ARRAY['EV', 'Commuter']),
    (2, 'X2 Cargo',
       '{"category": "Cargo", "performance": {"max_speed_kph": 32, "range_km": 80}, "regions": ["Midwest", "Southwest"]}'::jsonb,
       ARRAY['Cargo', 'Commercial']),
    (3, 'X1 Base',
       '{"category": "EV Scooter", "performance": {"max_speed_kph": 40, "range_km": 55}, "regions": ["Northeast", "Northwest"]}'::jsonb,
       ARRAY['EV', 'Budget']),
    (4, 'X3 Pro',
       '{"category": "Cargo", "performance": {"max_speed_kph": 30, "range_km": 90}, "regions": ["Southeast", "Southwest"]}'::jsonb,
       ARRAY['Cargo', 'Pro'])
)
SELECT r.region, COUNT(DISTINCT p.product_id) AS product_count
FROM ref_products p
CROSS JOIN LATERAL jsonb_array_elements_text(
  CASE WHEN jsonb_typeof(p.specs -> 'regions') = 'array'
       THEN p.specs -> 'regions' ELSE '[]'::jsonb END
) AS r(region)
GROUP BY r.region ORDER BY product_count DESC, r.region;

-- Actual sqlda analogue: distinct customers by purchased model
WITH expanded AS (
 SELECT c.customer_json ->> 'customer_id' AS customer_id,
        (s.sale_text::jsonb) ->> 'product_name' AS model
 FROM public.customer_sales c
 CROSS JOIN LATERAL jsonb_array_elements_text(
   CASE WHEN jsonb_typeof(c.customer_json -> 'sales') = 'array'
        THEN c.customer_json -> 'sales' ELSE '[]'::jsonb END
 ) AS s(sale_text)
)
SELECT model, COUNT(DISTINCT customer_id) AS customer_count
FROM expanded WHERE model IS NOT NULL
GROUP BY model ORDER BY customer_count DESC, model;
/* SQL NULL in the parent JSON produces SQL NULL on extraction, and the
set-returning function emits no rows, as with a missing key. The CASE
also handles JSON null and non-array values; LEFT JOIN LATERAL ... ON TRUE
would preserve parents when needed.

Note: count distinct parents, not occurrences; PostgreSQL 17
JSON_TABLE can express expansion declaratively but is not used here.
Expected: Northeast 2, Southeast 2, Southwest 2, Midwest 1, Northwest 1. */

-- Q4
-- Q4 (a): = ANY
WITH ref_products(product_id, model, category_tags) AS (
 VALUES (1,'X1 Pro',ARRAY['EV','Commuter']), (2,'X2 Cargo',ARRAY['Cargo','Commercial']),
 (3,'X1 Base',ARRAY['EV','Budget']), (4,'X3 Pro',ARRAY['Cargo','Pro'])
)
SELECT product_id, model FROM ref_products
WHERE 'EV' = ANY(category_tags);

-- Q4 (b): @> contains ALL elements of a specified set
WITH ref_products(product_id, model, category_tags) AS (
 VALUES (1,'X1 Pro',ARRAY['EV','Commuter']), (2,'X2 Cargo',ARRAY['Cargo','Commercial']),
 (3,'X1 Base',ARRAY['EV','Budget']), (4,'X3 Pro',ARRAY['Cargo','Pro'])
)
SELECT product_id, model FROM ref_products
WHERE category_tags @> ARRAY['EV','Commuter']::text[];

-- Q4 (c): && rows where the array overlaps with a specified set (at least one common element)
WITH ref_products(product_id, model, category_tags) AS (
 VALUES (1,'X1 Pro',ARRAY['EV','Commuter']), (2,'X2 Cargo',ARRAY['Cargo','Commercial']),
 (3,'X1 Base',ARRAY['EV','Budget']), (4,'X3 Pro',ARRAY['Cargo','Pro'])
)
SELECT product_id, model FROM ref_products
WHERE category_tags && ARRAY['Budget','Commercial']::text[];
/* 
 @> is containment: every requested tag must occur in the stored array, making
 it appropriate for products satisfying all selected requirements. && is overlap:
 any shared tag qualifies, making it appropriate for products matching at
 least one of several categories.
 Note: For large native-array columns, a GIN index can
 accelerate supported containment and overlap searches; inspect EXPLAIN first.
*/

-- Actual sqlda analogue: derived arrays (exercise 11.2).
-- Run the next three statements in the same session.
CREATE OR REPLACE TEMP VIEW lab7_email_sequences AS
SELECT customer_id, array_agg(email_subject::text ORDER BY sent_date) AS email_sequence
FROM public.emails GROUP BY customer_id;
SELECT customer_id FROM lab7_email_sequences
WHERE 'Black Friday. Green Cars.' = ANY(email_sequence);
SELECT customer_id FROM lab7_email_sequences
WHERE email_sequence @> ARRAY['Black Friday. Green Cars.','Save the Planet with some Holiday Savings.'];
SELECT customer_id FROM lab7_email_sequences
WHERE email_sequence && ARRAY['Black Friday. Green Cars.','Save the Planet with some Holiday Savings.'];
/* Note: derived arrays are a textbook-aligned extension, not native
stored columns. Containment ignores order and duplicate multiplicity.
Expected reference matches: ANY X1 Pro and X1 Base; containment X1 Pro;
overlap X1 Base and X2 Cargo. */
-- Q5
WITH ref_products(product_id, model, category_tags) AS (
 VALUES (1,'X1 Pro',ARRAY['EV','Commuter']), (2,'X2 Cargo',ARRAY['Cargo','Commercial']),
 (3,'X1 Base',ARRAY['EV','Budget']), (4,'X3 Pro',ARRAY['Cargo','Pro'])
), ref_product_details(product_id, product_family) AS (
 VALUES (1,'Scooter'),(2,'Cargo'),(3,'Scooter'),(4,'Cargo')
)
SELECT tag, COUNT(DISTINCT p.product_id) AS product_count
FROM ref_products p
JOIN ref_product_details d ON d.product_id = p.product_id
CROSS JOIN LATERAL unnest(p.category_tags) AS u(tag)
GROUP BY tag HAVING COUNT(DISTINCT p.product_id) >= 2
ORDER BY product_count DESC, tag;
/* 
unnest turns each array element into a row so the query can group and count
 products by tag after joining the product details table. In a normalized
 design, a product_tags(product_id, tag) junction table would already contain
 one row per tag and would replace the unnest operation with a regular join.
*/

-- Part C EXPLAIN ANALYZE (Question 5)
EXPLAIN (ANALYZE, BUFFERS)
WITH ref_products(product_id, model, category_tags) AS (
 VALUES (1,'X1 Pro',ARRAY['EV','Commuter']), (2,'X2 Cargo',ARRAY['Cargo','Commercial']),
 (3,'X1 Base',ARRAY['EV','Budget']), (4,'X3 Pro',ARRAY['Cargo','Pro'])
), ref_product_details(product_id, product_family) AS (
 VALUES (1,'Scooter'),(2,'Cargo'),(3,'Scooter'),(4,'Cargo')
)
SELECT tag, COUNT(DISTINCT p.product_id) AS product_count
FROM ref_products p
JOIN ref_product_details d ON d.product_id = p.product_id
CROSS JOIN LATERAL unnest(p.category_tags) AS u(tag)
GROUP BY tag HAVING COUNT(DISTINCT p.product_id) >= 2
ORDER BY product_count DESC, tag;
/* 
Sort  (cost=2.52..2.53 rows=3 width=40) (actual time=0.037..0.038 rows=2.00 loops=1)
  Sort Key: (count(DISTINCT "*VALUES*".column1)) DESC, u.tag
  Sort Method: quicksort  Memory: 25kB
  ->  GroupAggregate  (cost=2.07..2.50 rows=3 width=40) (actual time=0.030..0.033 rows=2.00 loops=1)
        Group Key: u.tag
        Filter: (count(DISTINCT "*VALUES*".column1) >= 2)
        Rows Removed by Filter: 4
        ->  Sort  (cost=2.07..2.17 rows=40 width=36) (actual time=0.026..0.027 rows=8.00 loops=1)
              Sort Key: u.tag, "*VALUES*".column1
              Sort Method: quicksort  Memory: 25kB
              ->  Nested Loop  (cost=0.10..1.01 rows=40 width=36) (actual time=0.015..0.021 rows=8.00 loops=1)
                    ->  Hash Join  (cost=0.10..0.21 rows=4 width=36) (actual time=0.010..0.012 rows=4.00 loops=1)
                          Hash Cond: ("*VALUES*".column1 = "*VALUES*_1".column1)
                          ->  Values Scan on "*VALUES*"  (cost=0.00..0.05 rows=4 width=36) (actual time=0.001..0.002 rows=4.00 loops=1)
                          ->  Hash  (cost=0.05..0.05 rows=4 width=4) (actual time=0.004..0.004 rows=4.00 loops=1)
                                Buckets: 1024  Batches: 1  Memory Usage: 9kB
                                ->  Values Scan on "*VALUES*_1"  (cost=0.00..0.05 rows=4 width=4) (actual time=0.000..0.001 rows=4.00 loops=1)
                    ->  Function Scan on unnest u  (cost=0.00..0.10 rows=10 width=32) (actual time=0.001..0.002 rows=2.00 loops=4)
Planning Time: 0.126 ms
Execution Time: 0.072 ms
*/

/* The top Sort has the highest reported actual end time (0.096 ms),
including its child work. Values Scan and Function Scan appear rather than
sequential or index scans of persistent tables, so this plan does not show
access to stored arrays. At ten million products, a normalized product_tags
junction table with suitable indexes could avoid repeated array expansion.
Verify server version: fractional actual row counts are not typical PG16
formatting. The primary Part C exercise below uses actual Q6 data. */

-- Actual sqlda extension s
WITH email_arrays AS (
 SELECT customer_id, array_agg(email_subject::text ORDER BY sent_date) AS subjects
 FROM public.emails GROUP BY customer_id
), expanded AS (
 SELECT a.customer_id, u.subject
 FROM email_arrays a CROSS JOIN LATERAL unnest(a.subjects) AS u(subject)
)
SELECT e.subject, COUNT(DISTINCT c.customer_id) AS customer_count
FROM expanded e JOIN public.customers c ON c.customer_id = e.customer_id
WHERE e.subject IS NOT NULL
GROUP BY e.subject HAVING COUNT(DISTINCT c.customer_id) > 100
ORDER BY customer_count DESC, e.subject;
/* With normalized rows, the emails table already provides one row per
email event, so the same join and aggregation can operate directly on it.
unnest() replaces the row-producing step otherwise supplied by the
normalized child relation.

Note: WITH ORDINALITY can retain array positions when order matters. */
-- Q6
SELECT kv.key AS numeric_attribute,
       ROUND(AVG(CASE WHEN jsonb_typeof(kv.value) = 'number' THEN kv.value::numeric END), 2) AS avg_numeric_value
FROM public.customer_sales AS cs
CROSS JOIN LATERAL jsonb_each(CASE WHEN jsonb_typeof(cs.customer_json) = 'object'
                    THEN cs.customer_json ELSE '{}'::jsonb END) AS kv(key, value)
WHERE jsonb_typeof(kv.value) = 'number'
GROUP BY kv.key
ORDER BY avg_numeric_value DESC;

/* 
 jsonb_each converts top-level JSON attributes into key/value rows, allowing
 numeric keys to be discovered and summarized without naming each key in advance.
 This unpivoting pattern is useful when JSON objects have varying numeric
 attributes; explicit ->> expressions are clearer when a fixed set of
 well-defined fields must be compared or validated.
*/

-- Nested sales extension 
SELECT kv.key, COUNT(*) AS observation_count, AVG(CASE WHEN jsonb_typeof(kv.value) = 'number'
                        THEN kv.value::numeric END) AS average_value
FROM public.customer_sales c
CROSS JOIN LATERAL jsonb_array_elements(
 CASE WHEN jsonb_typeof(c.customer_json -> 'sales') = 'array'
      THEN c.customer_json -> 'sales' ELSE '[]'::jsonb END
) AS s(sale)
CROSS JOIN LATERAL jsonb_each(
 CASE WHEN jsonb_typeof(s.sale) = 'object' THEN s.sale ELSE '{}'::jsonb END
) AS kv(key, value)
WHERE jsonb_typeof(kv.value) = 'number'
GROUP BY kv.key ORDER BY average_value DESC, kv.key;

EXPLAIN ANALYZE
SELECT kv.key, COUNT(*) AS observation_count, AVG(CASE WHEN jsonb_typeof(kv.value) = 'number'
                        THEN kv.value::numeric END) AS average_value
FROM public.customer_sales c
CROSS JOIN LATERAL jsonb_array_elements(
 CASE WHEN jsonb_typeof(c.customer_json -> 'sales') = 'array'
      THEN c.customer_json -> 'sales' ELSE '[]'::jsonb END
) AS s(sale)
CROSS JOIN LATERAL jsonb_each(
 CASE WHEN jsonb_typeof(s.sale) = 'object' THEN s.sale ELSE '{}'::jsonb END
) AS kv(key, value)
WHERE jsonb_typeof(kv.value) = 'number'
GROUP BY kv.key ORDER BY average_value DESC, kv.key;

/* Part C: 
 The node with the greatest
actual end time is the top Sort node (179.926 ms), including its child work;
compare loops and do not sum inclusive timings. The plan uses a Parallel
Sequential Scan on customer_sales, which indicates that PostgreSQL scans
the entire table in parallel without using an index, processing 50,000
rows across two loops (25,000 rows per loop). At ten million
rows I would maintain a typed sales child table or preaggregated metrics
by key to avoid repeatedly expanding every document for this workload.

Sort  (cost=180018.73..180018.73 rows=1 width=72) (actual time=179.798..179.926 rows=2.00 loops=1)
  Sort Key: (avg(CASE WHEN (jsonb_typeof(kv.value) = 'number'::text) THEN (kv.value)::numeric ELSE NULL::numeric END)) DESC, kv.key
  Sort Method: quicksort  Memory: 25kB
  Buffers: shared hit=2109
  ->  Finalize GroupAggregate  (cost=180018.46..180018.72 rows=1 width=72) (actual time=179.790..179.920 rows=2.00 loops=1)
        Group Key: kv.key
        Buffers: shared hit=2109
        ->  Gather Merge  (cost=180018.46..180018.69 rows=2 width=72) (actual time=179.775..179.905 rows=4.00 loops=1)
              Workers Planned: 1
              Workers Launched: 1
              Buffers: shared hit=2109
              ->  Sort  (cost=179018.45..179018.45 rows=1 width=72) (actual time=171.688..171.691 rows=2.00 loops=2)
                    Sort Key: kv.key
                    Sort Method: quicksort  Memory: 25kB
                    Buffers: shared hit=2109
                    Worker 0:  Sort Method: quicksort  Memory: 25kB
                    ->  Partial HashAggregate  (cost=179018.42..179018.44 rows=1 width=72) (actual time=171.667..171.670 rows=2.00 loops=2)
                          Group Key: kv.key
                          Batches: 1  Memory Usage: 32kB
                          Buffers: shared hit=2101
                          Worker 0:  Batches: 1  Memory Usage: 32kB
                          ->  Nested Loop  (cost=0.03..134900.78 rows=2941176 width=64) (actual time=0.030..155.683 rows=37711.00 loops=2)
                                Buffers: shared hit=2101
                                ->  Nested Loop  (cost=0.01..61219.13 rows=2941176 width=32) (actual time=0.019..45.618 rows=18855.50 loops=2)
                                      Buffers: shared hit=2101
                                      ->  Parallel Seq Scan on customer_sales c  (cost=0.00..2395.12 rows=29412 width=306) (actual time=0.005..2.492 rows=25000.00 loops=2)
                                            Buffers: shared hit=2101
                                      ->  Function Scan on jsonb_array_elements s  (cost=0.01..1.01 rows=100 width=32) (actual time=0.001..0.001 rows=0.75 loops=50000)
                                ->  Memoize  (cost=0.02..1.52 rows=1 width=64) (actual time=0.004..0.005 rows=2.00 loops=37711)
                                      Cache Key: s.sale
                                      Cache Mode: binary
                                      Hits: 0  Misses: 19121  Evictions: 0  Overflows: 0  Memory Usage: 6176kB
                                      Worker 0:  Hits: 0  Misses: 18590  Evictions: 0  Overflows: 0  Memory Usage: 6003kB
                                      ->  Function Scan on jsonb_each kv  (cost=0.01..1.51 rows=1 width=64) (actual time=0.003..0.004 rows=2.00 loops=37711)
                                            Filter: (jsonb_typeof(value) = 'number'::text)
                                            Rows Removed by Filter: 2
Planning Time: 0.102 ms
Execution Time: 180.340 ms */


/* This pattern profiles numeric fields across heterogeneous records
without enumerating keys beforehand. It is preferable to repeated ->>
expressions when keys vary or attribute-level summaries are required.
 */

-- Q7
SELECT customer_json ->> 'customer_id' AS customer_id
FROM public.customer_sales;
/* Proposed DDL only; do not execute against shared database.
ALTER TABLE public.customer_sales ADD COLUMN customer_id integer;

Attribute: public.customer_sales.customer_json, key customer_id.

Recommendation: Promote customer_id to a typed relational column, assuming
this table represents customer documents with identifiers matching the
customers table. The textbook's exercise 11.1 demonstrates this key in a
customer document. Confirm uniqueness, completeness and compatibility with
the parent table before deciding whether additional constraints are suitable.

Reason 1 - integrity and stable structure. Customer identity is a core
business attribute, rather than an optional descriptive property. An
integer column rejects nonnumeric identifiers at insertion and permits a
foreign key referencing customers.customer_id when the relationship is
validated. A JSON payload can omit the key or contain inconsistent types,
which increases the possibility of failed joins and misleading counts.

Reason 2 - query frequency and performance. Customer identifiers are natural
join and filtering keys for matching purchases to customer demographics or
marketing events. A typed column simplifies join expressions, supports
ordinary B-tree indexing, and gives the optimizer conventional column
statistics. An expression index can also accelerate JSON extraction, so
performance alone is not sufficient justification for migration.

Counterargument: Keeping identifiers inside JSON preserves the original
source payload and simplifies ingestion when upstream systems change their
schemas. It may be reasonable for an immutable staging table whose main
purpose is archival rather than repeated relational analysis.

Migration: Backfill the column after validating identifiers, enforce the
appropriate constraints, and establish one authoritative representation to
avoid inconsistent duplicate values. Retain the original JSON separately if
lineage or auditing requires it. This balances flexibility with reliability.
*/
/* Note: The criteria used here are stability, integrity, query frequency and flexibility.
PostgreSQL stored generated columns can expose derived scalar attributes
but do not independently normalize source data. */

-- Q7 alternative 
SELECT customer_json ->> 'email' AS customer_email
FROM public.customer_sales;
-- DDL statement:
-- ALTER TABLE public.customer_sales ADD COLUMN customer_email text;
/* 
 Table: public.customer_sales. JSONB column: customer_json. Key: email.

 The email address is a strong candidate for a relational column because it is
 a frequently interpretable, atomic customer attribute rather than a flexible
 collection of miscellaneous properties. The supplied customer_sales records
 store email alongside customer_id, first_name, last_name, phone and sales.
 Extracting it currently requires customer_json ->> 'email'. A dedicated
 customer_email text column would make its meaning and type visible in the
 schema, simplifying ordinary SELECT, JOIN and WHERE clauses. This reflects
 the design criterion of choosing relational columns for stable, regularly
 accessed attributes rather than repeatedly parsing semi-structured data.

 First, email is a natural lookup or matching field. A normal text column can
 support an ordinary B-tree index for equality searches and can participate
 directly in data-quality constraints, subject to the application's rules.
 Second, email is not a repeating group like the sales array; storing it as
 a scalar column makes validation, documentation and downstream reporting
 clearer. A migration would need to backfill existing values and ensure that
 the application maintains only one authoritative copy. Since email can change
 and may be shared, uniqueness must not be assumed without business rules.

 A genuine counterargument is that the JSONB document may arrive directly from
 an upstream customer API and preserving its original shape reduces ingestion
 friction. If source fields vary across versions or the email is rarely
 queried, retaining it in JSONB avoids extra schema migrations and duplicate
 storage. The appropriate decision depends on query frequency, governance,
 consistency requirements and ingestion flexibility.

Note: Normalizing a scalar into a column differs from
 normalizing a repeating sales array into a child table; both can improve
 queryability but solve different modeling problems.
*/


-- Part D: CRITIQUE - original query

WITH test_products(model, specs) AS (
    VALUES
    ('X1 Pro',   '{"category": "EV Scooter", "performance": {"max_speed_kph": 45}}'::jsonb),
    ('X2 Cargo', '{"category": "Cargo",      "performance": {"max_speed_kph": 32}}'::jsonb),
    ('X1 Base',  '{"category": "EV Scooter", "performance": {"max_speed_kph": 40}}'::jsonb),
    ('X3 Pro',   '{"category": "Cargo",      "performance": {"max_speed_kph": 30}}'::jsonb)
)
SELECT
    specs -> 'category'                        AS product_category,
    AVG((specs ->> 'max_speed_kph')::numeric)  AS avg_max_speed
FROM test_products
GROUP BY specs -> 'category'
ORDER BY avg_max_speed ASC;   -- prompt says fastest to slowest; ASC sorts slowest first

/* Error 1: -> returns JSONB strings with JSON quotation marks. GROUP BY
can legally group JSONB, so the grouping itself is not broken for these
values; the problem is the requested clean text output. ->> returns text.
Error 2: max_speed_kph is inside performance, not at the root. The missing
root key returns SQL NULL, the cast preserves NULL, and AVG ignores NULLs;
with no non-NULL inputs both category averages are NULL. This conceals the
actual speeds and prevents meaningful comparison.
Error 3: ASC orders non-NULL averages from low to high, contrary to the
prompt. With both averages NULL, the original query cannot demonstrate a
numeric ranking at all. DESC NULLS LAST makes the intended order explicit.
Expected original output: two quoted categories, both averages NULL;
relative order is unspecified. */

-- Corrected query

WITH test_products(model, specs) AS (
    VALUES
    ('X1 Pro',   '{"category": "EV Scooter", "performance": {"max_speed_kph": 45}}'::jsonb),
    ('X2 Cargo', '{"category": "Cargo",      "performance": {"max_speed_kph": 32}}'::jsonb),
    ('X1 Base',  '{"category": "EV Scooter", "performance": {"max_speed_kph": 40}}'::jsonb),
    ('X3 Pro',   '{"category": "Cargo",      "performance": {"max_speed_kph": 30}}'::jsonb)
)
SELECT specs ->> 'category' AS product_category,
       AVG((specs -> 'performance' ->> 'max_speed_kph')::numeric) AS avg_max_speed
FROM test_products
GROUP BY specs ->> 'category'
ORDER BY avg_max_speed DESC NULLS LAST, product_category;

-- Sources: 
-- Shan et al. (2025), SQL for Data Analytics, 4e, Ch. 10–11.
-- https://www.postgresql.org/docs/16/functions-json.html
-- https://www.postgresql.org/docs/16/functions-array.html
-- https://www.postgresql.org/docs/16/using-explain.html
-- https://www.postgresql.org/docs/17/release-17.html