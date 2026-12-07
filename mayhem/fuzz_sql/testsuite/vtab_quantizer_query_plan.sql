CREATE TABLE plan_seed(id INTEGER PRIMARY KEY, v TEXT NOT NULL);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 300)
INSERT INTO plan_seed
SELECT i, '[' || i || ',' || (i%7) || ',' || (i%11) || ',' ||
                  (i%13) || ',' || (i%17) || ',' || (i%19) || ',' ||
                  (i%23) || ',' || (i%29) || ']' FROM c;
CREATE VIRTUAL TABLE idx_plain USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=none, memory_mode=full, ef_search=160, brute_force_threshold=0);
CREATE VIRTUAL TABLE idx_pq_full USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=pq, pq_m=4, memory_mode=full, ef_search=160, brute_force_threshold=0);
CREATE VIRTUAL TABLE idx_pq_compact USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=pq, pq_m=4, memory_mode=compact, ef_search=160, brute_force_threshold=0);
CREATE VIRTUAL TABLE idx_rq_full USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=rabitq, memory_mode=full, ef_search=160, brute_force_threshold=0);
CREATE VIRTUAL TABLE idx_rq_compact USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=rabitq, memory_mode=compact, ef_search=160, brute_force_threshold=0);
INSERT INTO idx_plain(rowid, v) SELECT id, v FROM plan_seed;
INSERT INTO idx_pq_full(rowid, v) SELECT id, v FROM plan_seed;
INSERT INTO idx_pq_compact(rowid, v) SELECT id, v FROM plan_seed;
INSERT INTO idx_rq_full(rowid, v) SELECT id, v FROM plan_seed;
INSERT INTO idx_rq_compact(rowid, v) SELECT id, v FROM plan_seed;
SELECT rowid FROM idx_plain WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance LIMIT 1;
SELECT rowid FROM idx_pq_full WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance LIMIT 1;
SELECT rowid FROM idx_pq_compact WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance LIMIT 1;
SELECT rowid FROM idx_rq_full WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance LIMIT 1;
SELECT rowid FROM idx_rq_compact WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance LIMIT 1;
EXPLAIN QUERY PLAN SELECT rowid FROM idx_plain WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance;
EXPLAIN QUERY PLAN SELECT rowid FROM idx_pq_full WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance;
EXPLAIN QUERY PLAN SELECT rowid FROM idx_pq_compact WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance;
EXPLAIN QUERY PLAN SELECT rowid FROM idx_rq_full WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance;
EXPLAIN QUERY PLAN SELECT rowid FROM idx_rq_compact WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 10 ORDER BY distance;
SELECT (SELECT value FROM idx_plain_config WHERE key='quantizer'),
       (SELECT value FROM idx_plain_config WHERE key='memory_mode'),
       (SELECT value FROM idx_pq_full_config WHERE key='quantizer'),
       (SELECT value FROM idx_pq_full_config WHERE key='memory_mode'),
       (SELECT value FROM idx_pq_compact_config WHERE key='quantizer'),
       (SELECT value FROM idx_pq_compact_config WHERE key='memory_mode'),
       (SELECT value FROM idx_rq_full_config WHERE key='quantizer'),
       (SELECT value FROM idx_rq_full_config WHERE key='memory_mode'),
       (SELECT value FROM idx_rq_compact_config WHERE key='quantizer'),
       (SELECT value FROM idx_rq_compact_config WHERE key='memory_mode');
