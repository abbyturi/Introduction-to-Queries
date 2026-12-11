/*
 ALY 6420 | Lab 8: Query Performance 
*/

-- Q1
EXPLAIN
SELECT customer_id, first_name, last_name, city
FROM customers
WHERE state = 'TX';

/* Q1 | Observed PostgreSQL 18 plan
Seq Scan on customers  (cost=0.00..1661.00 rows=4835 width=31)
  Filter: (state = 'TX'::text)

 Observed access was Seq Scan on customers. Startup cost was 0.00, total cost
 was 1661.00, and estimated output was 4835 rows.
*/
/*
 Read the table access line. In cost=A..B, A estimates work before the
 first row and B estimates the work to complete that node. The rows value
 estimates output rows. The data contains 4,865 TX customers.
 Cost units combine modeled I/O and CPU work. Compare candidate plans for
 the same query on the same system. Startup cost matters when the executor
 can stop early, as with LIMIT. Measure elapsed time with EXPLAIN ANALYZE.

 Reference: Module 12.2 and Chapter 10 Exercise 10.1 cover cost and rows.
 PostgreSQL 18 adds buffer reporting by default to EXPLAIN ANALYZE.
 https://www.postgresql.org/docs/18/using-explain.html
 https://www.postgresql.org/docs/18/release-18.html
*/

-- Q2
EXPLAIN ANALYZE
SELECT c.customer_id,
       c.first_name,
       c.last_name,
       COUNT(*) AS purchase_count
FROM customers c
JOIN sales s ON c.customer_id = s.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY purchase_count DESC
LIMIT 20;

/* Q2 | Observed PostgreSQL 18 plan
Limit  (cost=5214.33..5214.38 rows=20 width=30) (actual time=79.404..79.411 rows=20.00 loops=1)
  Buffers: shared hit=1439
  ->  Sort  (cost=5214.33..5308.61 rows=37711 width=30) (actual time=79.399..79.403 rows=20.00 loops=1)
        Sort Key: (count(*)) DESC
        Sort Method: top-N heapsort  Memory: 26kB
        Buffers: shared hit=1439
        ->  HashAggregate  (cost=3833.75..4210.86 rows=37711 width=30) (actual time=64.408..72.347 rows=26590.00 loops=1)
              Group Key: c.customer_id, c.first_name, c.last_name
              Batches: 1  Memory Usage: 2585kB
              Buffers: shared hit=1436
              ->  Hash Join  (cost=2161.00..3456.64 rows=37711 width=22) (actual time=20.129..44.995 rows=37711.00 loops=1)
                    Hash Cond: (s.customer_id = c.customer_id)
                    Buffers: shared hit=1436
                    ->  Seq Scan on sales s  (cost=0.00..777.11 rows=37711 width=8) (actual time=0.029..5.218 rows=37711.00 loops=1)
                          Buffers: shared hit=400
                    ->  Hash  (cost=1536.00..1536.00 rows=50000 width=22) (actual time=19.855..19.856 rows=50000.00 loops=1)
                          Buckets: 65536  Batches: 1  Memory Usage: 3198kB
                          Buffers: shared hit=1036
                          ->  Seq Scan on customers c  (cost=0.00..1536.00 rows=50000 width=22) (actual time=0.015..9.496 rows=50000.00 loops=1)
                                Buffers: shared hit=1036
Planning:
  Buffers: shared hit=68 read=9
Planning Time: 2.887 ms
Execution Time: 80.706 ms

 The highest ending time was at Limit, actual time=79.404..79.411 ms
 per loop. It emitted 20.00 rows against an estimate of 20, with
 1 loop(s). The join was Hash Join. Total execution was 80.706 ms.
*/
/*
 COUNT(*) counts matching sales rows in the inner join. The second number
 in actual time=A..B is the ending time per loop. A parent includes child
 work, so its high ending time alone cannot identify the bottleneck. A
 Hash Join is a plausible choice for this equality join because one input
 can be hashed and probed by the other in a pass. Use the observed join
 node and its inputs to explain the chosen strategy.
 Compare estimated and actual rows at the reported node. A Limit can hide
 errors beneath it, so also inspect estimates at the join and aggregate.
 For a large discrepancy check statistics freshness and data skew. 

 Reference: Module 12.2 and Chapters 7, 8 and 10 cover joins, aggregation
 and cardinality. PostgreSQL 18 displays fractional per-loop row counts.
 https://www.postgresql.org/docs/18/using-explain.html
 https://www.postgresql.org/docs/18/release-18.html
*/

-- Q3
BEGIN;
DO $check$
BEGIN
    IF to_regclass('public.idx_customers_last_name') IS NOT NULL THEN
        RAISE EXCEPTION 'The practice index name already exists. Use a clean lab copy.';
    END IF;
END
$check$;

EXPLAIN
SELECT customer_id, first_name, last_name
FROM customers
WHERE last_name = 'Brown';

/* Q3 before | Observed PostgreSQL 18 plan
Seq Scan on customers  (cost=0.00..1661.00 rows=2 width=22)
  Filter: (last_name = 'Brown'::text)

 Observed before: Seq Scan on customers.
*/
CREATE INDEX idx_customers_last_name ON public.customers USING btree (last_name);

EXPLAIN
SELECT customer_id, first_name, last_name
FROM customers
WHERE last_name = 'Brown';

/* Q3 after | Observed PostgreSQL 18 plan
Bitmap Heap Scan on customers  (cost=4.31..12.07 rows=2 width=22)
  Recheck Cond: (last_name = 'Brown'::text)
  ->  Bitmap Index Scan on idx_customers_last_name  (cost=0.00..4.30 rows=2 width=0)
        Index Cond: (last_name = 'Brown'::text)

 Observed after: Bitmap Heap Scan on customers.
*/
DROP INDEX public.idx_customers_last_name;
COMMIT;

/*
 Brown matches 2 of 50,000 customers. A scan that
 reads only those matches may be much cheaper than reading the table.
 A sequential scan can still win for a small table or a common surname.
 Compare the scan nodes and look for Index Cond in the indexed plan.
 In PostgreSQL 16, a composite B-tree on (last_name, first_name) can
 restrict the scan by last_name, or by both columns. A first_name-only
 filter may be checked in the index but cannot narrow the scanned range.

 Reference: Module 12.3 and Chapter 10 Exercise 10.2 cover access paths
 and selectivity. PostgreSQL 18 can use B-tree skip scan for a first_name-only condition.
 It can seek separately across plausible values of last_name, and tends
 to help when the omitted leading column has few distinct values. The
 planner may still choose a sequential scan when many seeks cost more.
 https://www.postgresql.org/docs/18/indexes-multicolumn.html
 https://www.postgresql.org/docs/18/release-18.html
*/

-- Q4
EXPLAIN
SELECT customer_id, sales_amount, sales_transaction_date
FROM sales
WHERE EXTRACT(YEAR FROM sales_transaction_date) = 2021;

/* Q4 original | Observed PostgreSQL 18 plan
Seq Scan on sales  (cost=0.00..965.66 rows=189 width=24)
  Filter: (EXTRACT(year FROM sales_transaction_date) = '2021'::numeric)
*/
EXPLAIN
SELECT customer_id, sales_amount, sales_transaction_date
FROM sales
WHERE sales_transaction_date >= DATE '2021-01-01'
  AND sales_transaction_date < DATE '2022-01-01';

/* Q4 rewrite | Observed PostgreSQL 18 plan
Seq Scan on sales  (cost=0.00..965.66 rows=4091 width=24)
  Filter: ((sales_transaction_date >= '2021-01-01'::date) AND (sales_transaction_date < '2022-01-01'::date))

 Observed original: Seq Scan on sales.
 Observed rewrite: Seq Scan on sales.
*/
/*
 EXTRACT evaluates an expression for each timestamp. An ordinary B-tree
 on the timestamp cannot use that expression as a direct range condition.
 The half-open range includes every time on December 31 and excludes
 midnight on January 1, 2022. It gives a matching timestamp B-tree a range
 it can search. Both predicates selected 4,031 sales in the supplied data,
 which has no date index. A sequential scan can still be the cheapest
 choice with an index when many rows qualify.

 Reference: Module 12.4 and Chapters 10 and 12 cover index eligibility and
 date handling. PostgreSQL 18 introduced asynchronous I/O that can improve
 sequential and bitmap heap scans. Benchmark the range on the deployment
 version. On a range-partitioned table, also inspect partition pruning.
 https://www.postgresql.org/docs/18/indexes-types.html
 https://www.postgresql.org/docs/18/release-18.html
 https://www.postgresql.org/docs/19/ddl-partitioning.html
*/

-- Q5
EXPLAIN ANALYZE
SELECT c.customer_id, c.first_name, c.last_name,
       (SELECT MAX(s.sales_transaction_date)
        FROM sales s
        WHERE s.customer_id = c.customer_id) AS most_recent_purchase
FROM customers c
ORDER BY most_recent_purchase DESC NULLS LAST
LIMIT 20;

/* Q5 original | Observed PostgreSQL 18 plan
Limit  (cost=418866.48..418866.53 rows=20 width=30) (actual time=133.401..133.407 rows=20.00 loops=1)
  Buffers: shared hit=138028 read=96
  ->  Sort  (cost=418866.48..418991.48 rows=50000 width=30) (actual time=133.400..133.404 rows=20.00 loops=1)
        Sort Key: ((SubPlan 1)) DESC NULLS LAST
        Sort Method: top-N heapsort  Memory: 27kB
        Buffers: shared hit=138028 read=96
        ->  Seq Scan on customers c  (cost=0.00..417536.00 rows=50000 width=30) (actual time=0.071..121.685 rows=50000.00 loops=1)
              Buffers: shared hit=138025 read=96
              SubPlan 1
                ->  Aggregate  (cost=8.31..8.32 rows=1 width=8) (actual time=0.002..0.002 rows=1.00 loops=50000)
                      Buffers: shared hit=136989 read=96
                      ->  Index Scan using lab8_validation_sales_customer_id on sales s  (cost=0.29..8.31 rows=1 width=8) (actual time=0.001..0.002 rows=0.75 loops=50000)
                            Index Cond: (customer_id = c.customer_id)
                            Index Searches: 50000
                            Buffers: shared hit=136989 read=96
Planning:
  Buffers: shared hit=37 read=1
Planning Time: 3.558 ms
Execution Time: 133.953 ms
*/
EXPLAIN ANALYZE
SELECT c.customer_id, c.first_name, c.last_name, s.most_recent_purchase
FROM customers c
LEFT JOIN (
    SELECT customer_id, MAX(sales_transaction_date) AS most_recent_purchase
    FROM sales
    GROUP BY customer_id
) s ON c.customer_id = s.customer_id
ORDER BY most_recent_purchase DESC NULLS LAST
LIMIT 20;

/* Q5 rewrite | Observed PostgreSQL 18 plan
Limit  (cost=4795.15..4795.20 rows=20 width=30) (actual time=66.749..66.759 rows=20.00 loops=1)
  Buffers: shared hit=1436
  ->  Sort  (cost=4795.15..4920.15 rows=50000 width=30) (actual time=66.747..66.755 rows=20.00 loops=1)
        Sort Key: s.most_recent_purchase DESC NULLS LAST
        Sort Method: top-N heapsort  Memory: 27kB
        Buffers: shared hit=1436
        ->  Hash Left Join  (cost=1797.41..3464.67 rows=50000 width=30) (actual time=37.904..58.858 rows=50000.00 loops=1)
              Hash Cond: (c.customer_id = s.customer_id)
              Buffers: shared hit=1436
              ->  Seq Scan on customers c  (cost=0.00..1536.00 rows=50000 width=22) (actual time=0.015..4.671 rows=50000.00 loops=1)
                    Buffers: shared hit=1036
              ->  Hash  (cost=1477.51..1477.51 rows=25592 width=16) (actual time=37.720..37.723 rows=26590.00 loops=1)
                    Buckets: 32768  Batches: 1  Memory Usage: 1503kB
                    Buffers: shared hit=400
                    ->  Subquery Scan on s  (cost=965.67..1477.51 rows=25592 width=16) (actual time=20.386..30.269 rows=26590.00 loops=1)
                          Buffers: shared hit=400
                          ->  HashAggregate  (cost=965.67..1221.59 rows=25592 width=16) (actual time=20.384..26.995 rows=26590.00 loops=1)
                                Group Key: sales.customer_id
                                Batches: 1  Memory Usage: 2329kB
                                Buffers: shared hit=400
                                ->  Seq Scan on sales  (cost=0.00..777.11 rows=37711 width=16) (actual time=0.021..3.526 rows=37711.00 loops=1)
                                      Buffers: shared hit=400
Planning:
  Buffers: shared hit=4
Planning Time: 0.228 ms
Execution Time: 67.651 ms

 The original SubPlan ran 50,000 times. The rewrite used
 HashAggregate and Hash Left Join, with no SubPlan.
 Execution Time was 133.953 ms originally and 67.651 ms after the
 rewrite. The deterministic EXCEPT ALL check returned 0 differing rows.
*/
/*
 The correlated aggregate can execute once per customer, even with a
 LIMIT, because sorting needs the calculated date. The grouped rewrite
 aggregates sales once at customer grain and joins those results. LEFT
 JOIN preserves customers with no sales and their NULL purchase date.
 Use the plans to compare SubPlan loops, join and aggregate nodes, and
 Execution Time. A selective outer query with an indexed inner lookup
 can have a different outcome.

 The validation below compares the deterministic versions of the top 20.
 The published baseline sorts only by date. If the cutoff falls in a tie,
 the published versions may pick different members of that tie. The
 supplied dump has no tie at this cutoff. The check repeats correlated
 work and can take time on a copy without a sales customer_id index.
*/
WITH original AS (
    SELECT c.customer_id, c.first_name, c.last_name,
           (SELECT MAX(s.sales_transaction_date)
            FROM sales s
            WHERE s.customer_id = c.customer_id) AS most_recent_purchase
    FROM customers c
    ORDER BY most_recent_purchase DESC NULLS LAST, c.customer_id
    LIMIT 20
), rewritten AS (
    SELECT c.customer_id, c.first_name, c.last_name, s.most_recent_purchase
    FROM customers c
    LEFT JOIN (
        SELECT customer_id, MAX(sales_transaction_date) AS most_recent_purchase
        FROM sales
        GROUP BY customer_id
    ) s ON c.customer_id = s.customer_id
    ORDER BY most_recent_purchase DESC NULLS LAST, c.customer_id
    LIMIT 20
)
SELECT COUNT(*) AS differing_rows
FROM (
    (SELECT * FROM original EXCEPT ALL SELECT * FROM rewritten)
    UNION ALL
    (SELECT * FROM rewritten EXCEPT ALL SELECT * FROM original)
) differences;

/*
 Reference: Module 12.4 and Chapters 7, 8 and 10 cover correlated work,
 outer joins and grouping. Read repeated-node timings with loops and repeat
 comparable runs. PostgreSQL 19 improved the clock used for performance
 measurements, including EXPLAIN ANALYZE with timing enabled.
 https://www.postgresql.org/docs/18/queries-table-expressions.html
 https://www.postgresql.org/docs/19/using-explain.html
 https://www.postgresql.org/docs/19/release-19.html
*/

-- Q6
EXPLAIN ANALYZE
SELECT *
FROM customers c
WHERE LOWER(c.email) LIKE '%@gmail.com'
  AND (
      SELECT COUNT(*)
      FROM sales s
      WHERE s.customer_id = c.customer_id
  ) > 2;

/* Q6 original | Observed PostgreSQL 18 plan
Seq Scan on customers c  (cost=0.00..43571911.00 rows=2 width=140) (actual time=22.329..22.331 rows=0.00 loops=1)
  Filter: ((lower(email) ~~ '%@gmail.com'::text) AND ((SubPlan 1) > 2))
  Rows Removed by Filter: 50000
  Buffers: shared hit=1036
  SubPlan 1
    ->  Aggregate  (cost=871.39..871.40 rows=1 width=8) (never executed)
          ->  Seq Scan on sales s  (cost=0.00..871.39 rows=1 width=0) (never executed)
                Filter: (customer_id = c.customer_id)
Planning:
  Buffers: shared hit=44
Planning Time: 1.741 ms
Execution Time: 22.369 ms

 The email filter matched zero customers and the SubPlan never executed.
*/

SELECT COUNT(*) AS gmail_customers
FROM customers
WHERE LOWER(email) LIKE '%@gmail.com';

/*
 1. SELECT * asks for every customer column. If the consumer needs only
    customer_id, first_name, last_name and email, list them explicitly to
    reduce row width and transfer. Use that same projection to verify the
    rewrite. Select c.* if the consumer requires the full original output.
 2. LOWER plus a leading wildcard cannot do a direct suffix lookup in an
    ordinary B-tree on email. For this fixed suffix, compare
    LOWER(RIGHT(email, LENGTH('@gmail.com'))) to '@gmail.com' and index
    that exact expression. Expression indexes add write maintenance.
 3. The scalar correlated COUNT(*) can repeat work per candidate. Group
    sales by customer_id, keep groups with HAVING COUNT(*) > 2, then join.
    Customers with zero sales fail the threshold in both forms. The SQL
    in the lab uses a scalar COUNT, while the rubric mentions IN.
*/
BEGIN;
CREATE INDEX idx_lab8_email_suffix
    ON public.customers (LOWER(RIGHT(email, LENGTH('@gmail.com'))));

EXPLAIN ANALYZE
SELECT c.customer_id, c.first_name, c.last_name, c.email
FROM customers c
JOIN (
    SELECT customer_id
    FROM sales
    GROUP BY customer_id
    HAVING COUNT(*) > 2
) s ON c.customer_id = s.customer_id
WHERE LOWER(RIGHT(c.email, LENGTH('@gmail.com'))) = '@gmail.com';

/* Q6 rewrite | Observed PostgreSQL 18 plan
Hash Join  (cost=1562.92..1915.24 rows=43 width=45) (actual time=0.122..0.124 rows=0.00 loops=1)
  Hash Cond: (sales.customer_id = c.customer_id)
  Buffers: shared read=2
  ->  HashAggregate  (cost=965.67..1285.57 rows=8531 width=8) (never executed)
        Group Key: sales.customer_id
        Filter: (count(*) > 2)
        ->  Seq Scan on sales  (cost=0.00..777.11 rows=37711 width=8) (never executed)
  ->  Hash  (cost=594.13..594.13 rows=250 width=45) (actual time=0.111..0.112 rows=0.00 loops=1)
        Buckets: 1024  Batches: 1  Memory Usage: 8kB
        Buffers: shared read=2
        ->  Bitmap Heap Scan on customers c  (cost=6.23..594.13 rows=250 width=45) (actual time=0.110..0.111 rows=0.00 loops=1)
              Recheck Cond: (lower("right"(email, 10)) = '@gmail.com'::text)
              Buffers: shared read=2
              ->  Bitmap Index Scan on idx_lab8_email_suffix  (cost=0.00..6.17 rows=250 width=0) (actual time=0.075..0.075 rows=0.00 loops=1)
                    Index Cond: (lower("right"(email, 10)) = '@gmail.com'::text)
                    Index Searches: 1
                    Buffers: shared read=2
Planning:
  Buffers: shared hit=11 read=1
Planning Time: 1.790 ms
Execution Time: 0.586 ms

 The rewrite also emitted zero rows on the supplied dump.
*/
ROLLBACK;

/*
 Supplemental demonstration on the ZoomZoom dump.
 Gmail matches zero customers in this dump. The following example uses
 @nsw.gov.au in both variants, with 129 matching customers and 8 above
 the purchase threshold. The same four columns make the timing comparison
 use a common result shape. The original Gmail question appears above.
*/
BEGIN;

EXPLAIN ANALYZE
SELECT c.customer_id, c.first_name, c.last_name, c.email
FROM customers c
WHERE LOWER(c.email) LIKE '%@nsw.gov.au'
  AND (SELECT COUNT(*) FROM sales s WHERE s.customer_id = c.customer_id) > 2;

/* Q6 demo original | Observed PostgreSQL 18 plan
Seq Scan on customers c  (cost=0.00..43571911.00 rows=2 width=45) (actual time=22.669..433.796 rows=8.00 loops=1)
  Filter: ((lower(email) ~~ '%@nsw.gov.au'::text) AND ((SubPlan 1) > 2))
  Rows Removed by Filter: 49992
  Buffers: shared hit=52636
  SubPlan 1
    ->  Aggregate  (cost=871.39..871.40 rows=1 width=8) (actual time=3.191..3.191 rows=1.00 loops=129)
          Buffers: shared hit=51600
          ->  Seq Scan on sales s  (cost=0.00..871.39 rows=1 width=0) (actual time=2.093..3.172 rows=0.92 loops=129)
                Filter: (customer_id = c.customer_id)
                Rows Removed by Filter: 37710
                Buffers: shared hit=51600
Planning:
  Buffers: shared hit=6
Planning Time: 1.272 ms
Execution Time: 433.853 ms
*/
CREATE INDEX idx_lab8_demo_suffix
    ON public.customers (LOWER(RIGHT(email, LENGTH('@nsw.gov.au'))));

EXPLAIN ANALYZE
SELECT c.customer_id, c.first_name, c.last_name, c.email
FROM customers c
JOIN (
    SELECT customer_id
    FROM sales
    GROUP BY customer_id
    HAVING COUNT(*) > 2
) s ON c.customer_id = s.customer_id
WHERE LOWER(RIGHT(c.email, LENGTH('@nsw.gov.au'))) = '@nsw.gov.au';

/* Q6 demo rewrite | Observed PostgreSQL 18 plan
Hash Join  (cost=1562.92..1915.24 rows=43 width=45) (actual time=14.098..18.402 rows=8.00 loops=1)
  Hash Cond: (sales.customer_id = c.customer_id)
  Buffers: shared hit=523 read=2
  ->  HashAggregate  (cost=965.67..1285.57 rows=8531 width=8) (actual time=13.605..17.868 rows=1983.00 loops=1)
        Group Key: sales.customer_id
        Filter: (count(*) > 2)
        Batches: 1  Memory Usage: 2329kB
        Rows Removed by Filter: 24607
        Buffers: shared hit=400
        ->  Seq Scan on sales  (cost=0.00..777.11 rows=37711 width=8) (actual time=0.011..2.825 rows=37711.00 loops=1)
              Buffers: shared hit=400
  ->  Hash  (cost=594.13..594.13 rows=250 width=45) (actual time=0.255..0.258 rows=129.00 loops=1)
        Buckets: 1024  Batches: 1  Memory Usage: 18kB
        Buffers: shared hit=123 read=2
        ->  Bitmap Heap Scan on customers c  (cost=6.23..594.13 rows=250 width=45) (actual time=0.096..0.224 rows=129.00 loops=1)
              Recheck Cond: (lower("right"(email, 11)) = '@nsw.gov.au'::text)
              Heap Blocks: exact=123
              Buffers: shared hit=123 read=2
              ->  Bitmap Index Scan on idx_lab8_demo_suffix  (cost=0.00..6.17 rows=250 width=0) (actual time=0.063..0.063 rows=129.00 loops=1)
                    Index Cond: (lower("right"(email, 11)) = '@nsw.gov.au'::text)
                    Index Searches: 1
                    Buffers: shared read=2
Planning:
  Buffers: shared hit=9 read=1
Planning Time: 1.742 ms
Execution Time: 19.090 ms

 The supplemental baseline executed its sales SubPlan 129 times.
 The rewrite had no SubPlan. Execution Time changed from
 433.853 ms to 19.090 ms. Both returned 8 rows and the
 comparison found 0 differences.
*/
WITH original AS (
    SELECT c.customer_id, c.first_name, c.last_name, c.email
    FROM customers c
    WHERE LOWER(c.email) LIKE '%@nsw.gov.au'
      AND (SELECT COUNT(*) FROM sales s WHERE s.customer_id = c.customer_id) > 2
), rewritten AS (
    SELECT c.customer_id, c.first_name, c.last_name, c.email
    FROM customers c
    JOIN (
        SELECT customer_id
        FROM sales
        GROUP BY customer_id
        HAVING COUNT(*) > 2
    ) s ON c.customer_id = s.customer_id
    WHERE LOWER(RIGHT(c.email, LENGTH('@nsw.gov.au'))) = '@nsw.gov.au'
)
SELECT (SELECT COUNT(*) FROM original) AS baseline_rows,
       (SELECT COUNT(*) FROM rewritten) AS rewritten_rows,
       (SELECT COUNT(*) FROM (
           (SELECT * FROM original EXCEPT ALL SELECT * FROM rewritten)
           UNION ALL
           (SELECT * FROM rewritten EXCEPT ALL SELECT * FROM original)
       ) differences) AS differing_rows;
ROLLBACK;

/*
 Diagnostic reflection
 I first checked the number of customers matching the email filter and
 whether the plan executed the correlated SubPlan. The supplied dump has
 zero Gmail matches, so I used the supplemental suffix for a comparison
 that exercises the sales predicate. It matches 129 customers, eight of
 whom pass the purchase threshold. I addressed the correlated count first:
 a sales scan per candidate repeats work, while grouping sales computes
 each count once. I then matched the suffix predicate to an expression
 index and used the same four columns for the comparison. I checked the
 output in both directions with EXCEPT ALL. To assess improvement I
 observed 129 SubPlan loops in the supplemental baseline and zero in
 the rewrite. Execution Time changed from 433.853 ms to 19.090 ms. Index creation is outside the
 timed query, and run order can affect cache state.

 Reference: Module 12.4 and Chapters 5, 7, 8 and 10 cover projection,
 indexable predicates and preaggregation. PostgreSQL 18 added an index
 search count to EXPLAIN ANALYZE, useful for distinguishing index accesses
 from node invocations on newer systems.
 https://www.postgresql.org/docs/18/indexes-expressional.html
 https://www.postgresql.org/docs/18/release-18.html
*/

-- Q7 - Evaluating AI-generated performance analysis

-- Original query
EXPLAIN ANALYZE
SELECT c.customer_id, c.first_name, c.last_name
FROM customers c
WHERE (
    SELECT MAX(s.sales_amount)
    FROM sales s
    WHERE s.customer_id = c.customer_id
) > 500
ORDER BY c.last_name;

/*
Recorded EXPLAIN ANALYZE output - original query

Sort  (cost=42372839.75..42372881.42 rows=16667 width=22) (actual time=94702.296..94703.344 rows=13827.00 loops=1)
  Sort Key: c.last_name
  Sort Method: quicksort  Memory: 952kB
  Buffers: shared hit=18799627 read=1422
  ->  Seq Scan on customers c  (cost=0.00..42371671.00 rows=16667 width=22) (actual time=40.278..94660.830 rows=13827.00 loops=1)
        Filter: ((SubPlan 1) > '500'::double precision)
        Rows Removed by Filter: 36173
        Buffers: shared hit=18799624 read=1422
        SubPlan 1
          ->  Aggregate  (cost=847.39..847.40 rows=1 width=8) (actual time=1.890..1.890 rows=1.00 loops=50000)
                Buffers: shared hit=18799624 read=376
                ->  Seq Scan on sales s  (cost=0.00..847.39 rows=1 width=8) (actual time=1.339..1.888 rows=0.75 loops=50000)
                      Filter: (customer_id = c.customer_id)
                      Rows Removed by Filter: 37710
                      Buffers: shared hit=18799624 read=376
Planning:
  Buffers: shared hit=103 read=8 dirtied=4
Planning Time: 6.161 ms
Execution Time: 94704.272 ms
*/

-- AI "corrected" query
EXPLAIN ANALYZE
SELECT DISTINCT c.customer_id, c.first_name, c.last_name
FROM customers c
WHERE (
    SELECT MAX(s.sales_amount)
    FROM sales s
    WHERE s.customer_id = c.customer_id
) > 500
ORDER BY c.last_name;

/*
Recorded EXPLAIN ANALYZE output - AI "corrected" query

Unique  (cost=42372839.75..42373006.42 rows=16667 width=22) (actual time=91430.179..91433.705 rows=13827.00 loops=1)
  Buffers: shared hit=18801049
  ->  Sort  (cost=42372839.75..42372881.42 rows=16667 width=22) (actual time=91430.174..91431.477 rows=13827.00 loops=1)
        Sort Key: c.last_name, c.customer_id, c.first_name
        Sort Method: quicksort  Memory: 952kB
        Buffers: shared hit=18801049
        ->  Seq Scan on customers c  (cost=0.00..42371671.00 rows=16667 width=22) (actual time=11.936..91398.558 rows=13827.00 loops=1)
              Filter: ((SubPlan 1) > '500'::double precision)
              Rows Removed by Filter: 36173
              Buffers: shared hit=18801046
              SubPlan 1
                ->  Aggregate  (cost=847.39..847.40 rows=1 width=8) (actual time=1.826..1.826 rows=1.00 loops=50000)
                      Buffers: shared hit=18800000
                      ->  Seq Scan on sales s  (cost=0.00..847.39 rows=1 width=8) (actual time=1.294..1.824 rows=0.75 loops=50000)
                            Filter: (customer_id = c.customer_id)
                            Rows Removed by Filter: 37710
                            Buffers: shared hit=18800000
Planning:
  Buffers: shared hit=5
Planning Time: 0.110 ms
Execution Time: 91434.616 ms
*/

/*
Q7 CRITIQUE

1. Interpreting EXPLAIN ANALYZE row counts

   AI claim
   "The plan shows rows=1 for the correlated subquery node, which means
   PostgreSQL only scanned 1 row each time it ran - so the subquery is
   actually very efficient."

   What is actually true
   The Aggregate's estimated rows=1 is its estimated output cardinality.
   Its actual rows=1.00 is the average output per loop. A scalar MAX
   emits one result row per execution, with NULL if it receives no
   non-NULL input values.

   The child Seq Scan on sales shows the work required to produce that
   result. It ran 50,000 times. Each loop returned an average of 0.75
   matching sales rows and rejected about 37,710 rows at the filter.
   Across all loops, that is about 1.89 billion row examinations.

   Production consequence
   Reading output rows as rows scanned can hide the main source of
   latency. A team could spend time tuning the outer sort while each
   execution still performs 50,000 scans of sales.

2. When PostgreSQL uses a B-tree index

   AI claim
   "The Seq Scan on customers shows rows=5000; you should add an index:
   CREATE INDEX idx_customers_id ON customers(customer_id). Any index
   on this table will force the planner to use an index scan and
   eliminate the sequential scan."

   What is actually true
   PostgreSQL uses cost-based planning. It weighs selectivity, table
   statistics, and estimated access costs when comparing available
   scan paths. An available B-tree index does not force an index scan.
   The proposed index on customers(customer_id) neither provides the
   requested ordering by last_name nor helps the inner scan look up
   rows in sales.

   In the recorded baseline, the customers scan estimated 16,667
   output rows. It returned 13,827 rows and rejected 36,173, accounting
   for 50,000 customer rows examined.

   Production consequence
   Creating the proposed index can consume storage and add maintenance
   work to writes while leaving the repeated sales scans in place.

3. Adding DISTINCT to the outer SELECT

   AI claim
   "I have also improved the query by adding DISTINCT to the outer
   SELECT, which prevents the correlated subquery from running
   redundantly for duplicate customer IDs."

   What is actually true
   DISTINCT deduplicates the complete projected row, which includes
   customer_id, first_name, and last_name. The customers scan applies
   the correlated filter before the Sort and Unique nodes run. Both
   plans execute the Aggregate and the sales scan 50,000 times.

   The DISTINCT plan sorts by all three projected columns and adds a
   Unique node. Both Sort and Unique output 13,827 rows, so Unique
   removed zero rows. The recorded execution times were 94,704.272 ms
   for the original and 91,434.616 ms for the DISTINCT version. The
   original reported 1,422 shared buffer reads, and the DISTINCT run
   reported shared hits with no shared reads shown. The two timings
   alone cannot establish a speedup from DISTINCT. The loop counts
   directly show that the repeated scans remained.

   Production consequence
   The repeated scans still consume resources, and sorting on more
   columns and applying Unique adds work. If callers rely on duplicate
   projected rows, DISTINCT can also change the result's multiplicity.
*/

-- Optional rewrite - EXISTS
-- MAX(sales_amount) exceeds 500 exactly when at least one matching sale
-- exceeds 500. Both WHERE clauses exclude customers with no matching
-- sales or only NULL sale amounts. Multiple qualifying sales still
-- produce one result per qualifying row in customers.
EXPLAIN ANALYZE
SELECT c.customer_id, c.first_name, c.last_name
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM sales s
    WHERE s.customer_id = c.customer_id
      AND s.sales_amount > 500
)
ORDER BY c.last_name;


/* Reference
 
1. Using EXPLAIN (14.1)
   Read estimated and actual row counts, loops, filters, and scan costs.
   https://www.postgresql.org/docs/18/using-explain.html

2. B-Tree Indexes (11.2.1)
   See which predicates and sort orders a B-tree index can support.
   https://www.postgresql.org/docs/18/indexes-types.html#INDEXES-TYPES-BTREE

3. SELECT DISTINCT (7.3.3)
   See how DISTINCT removes duplicates across the selected columns.
   https://www.postgresql.org/docs/18/queries-select-lists.html#QUERIES-DISTINCT

4. Aggregate Functions (9.21)
   Check how MAX handles NULL values and empty input.
   https://www.postgresql.org/docs/18/functions-aggregate.html

5. EXISTS (9.24.1)
   See how EXISTS tests whether a correlated subquery returns a row.
   https://www.postgresql.org/docs/18/functions-subquery.html#FUNCTIONS-SUBQUERY-EXISTS

6. SQL for Data Analytics, 4th ed., Chapter 10, Performant SQL.

*/
