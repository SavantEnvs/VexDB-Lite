CREATE VIRTUAL TABLE bad_none USING GRAPH_INDEX(v FLOAT[8], memory_mode=compact, quantizer=none);
CREATE VIRTUAL TABLE bad_name USING GRAPH_INDEX(v FLOAT[8], quantizer=other);
CREATE VIRTUAL TABLE bad_mix USING GRAPH_INDEX(v FLOAT[8], quantizer=rabitq, pq_m=4);
CREATE VIRTUAL TABLE bad_divisor USING GRAPH_INDEX(v FLOAT[8], quantizer=pq, pq_m=3);
CREATE VIRTUAL TABLE bad_number USING GRAPH_INDEX(v FLOAT[8], quantizer=pq, pq_m=abc);
CREATE VIRTUAL TABLE auto_pq USING GRAPH_INDEX(v FLOAT[8], memory_mode=compact);
SELECT value FROM auto_pq_config WHERE key = 'quantizer';
SELECT value FROM auto_pq_config WHERE key = 'pq_m';
DROP TABLE auto_pq;
CREATE VIRTUAL TABLE idx_tail USING GRAPH_INDEX(v FLOAT[6], metric=l2, quantizer=pq, pq_m=3, memory_mode=compact, ef_search=160, brute_force_threshold=0);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 300)
INSERT INTO idx_tail(rowid, v)
SELECT i, '[' || i || ',' || (i%7) || ',' || (i%11) || ',' ||
                  (i%13) || ',' || (i%17) || ',' || (i%19) || ']' FROM c;
SELECT count(*) FROM (SELECT rowid FROM idx_tail WHERE v MATCH '[123,4,2,6,4,9]' AND k = 160) WHERE rowid = 123;
DROP TABLE idx_tail;
CREATE VIRTUAL TABLE idx_full USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=pq, pq_m=4, memory_mode=full, ef_search=160, brute_force_threshold=0);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 180)
INSERT INTO idx_full(rowid, v)
SELECT i, '[' || i || ',' || (i%7) || ',' || (i%11) || ',' || (i%13) || ',' ||
                  (i%17) || ',' || (i%19) || ',' || (i%23) || ',' || (i%29) || ']' FROM c;
SELECT count(*) FROM (SELECT rowid FROM idx_full WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 64) WHERE rowid = 125;
INSERT INTO idx_full(rowid, v) VALUES (8501, '[150,3,8,8,16,0,15,8]');
SELECT group_concat(kind, ',') FROM (SELECT DISTINCT kind FROM idx_full_graph ORDER BY kind);
SELECT count(*) FROM (SELECT rowid FROM idx_full WHERE v MATCH '[150,3,8,8,16,0,15,8]' AND k = 64) WHERE rowid = 8501;
CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=pq, pq_m=4, memory_mode=compact, m=16, ef_construction=160, ef_search=160, brute_force_threshold=0);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 240)
INSERT INTO idx(rowid, v)
SELECT i, vexdb_f32('[' || i || ',' || (i%7) || ',' || (i%11) || ',' ||
                          (i%13) || ',' || (i%17) || ',' || (i%19) || ',' ||
                          (i%23) || ',' || (i%29) || ']') FROM c;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 64) WHERE rowid = 125;
INSERT INTO idx(rowid, v) VALUES (9001, '[150,3,8,8,16,0,15,8]');
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[150,3,8,8,16,0,15,8]' AND k = 64) WHERE rowid = 9001;
SELECT group_concat(kind, ',') FROM (SELECT DISTINCT kind FROM idx_graph ORDER BY kind);
SELECT count(*) FROM idx_graph WHERE kind = 4;
SELECT count(*) FROM idx_graph WHERE kind = 4;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[150,3,8,8,16,0,15,8]' AND k = 64) WHERE rowid = 9001;
INSERT INTO idx(rowid, v) VALUES (9002, '[175,0,0,7,7,6,17,4]');
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[175,0,0,7,7,6,17,4]' AND k = 64) WHERE rowid = 9002;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[175,0,0,7,7,6,17,4]' AND k = 64) WHERE rowid = 9002;
DELETE FROM idx WHERE rowid = 9001;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[150,3,8,8,16,0,15,8]' AND k = 64) WHERE rowid = 9001;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[150,3,8,8,16,0,15,8]' AND k = 64) WHERE rowid = 9001;
CREATE VIRTUAL TABLE idx_cos USING GRAPH_INDEX(v FLOAT[8], metric=cosine, quantizer=pq, pq_m=4, memory_mode=compact, ef_search=160, brute_force_threshold=0);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 200)
INSERT INTO idx_cos(rowid, v)
SELECT i, '[' || 0.01 || ',' || (1 + i%9) || ',' || (2 + i%7) || ',' ||
                  (3 + i%5) || ',' || (4 + i%11) || ',' || (5 + i%13) || ',' ||
                  (6 + i%17) || ',' || (7 + i%19) || ']' FROM c;
INSERT INTO idx_cos(rowid, v) VALUES (7001, '[100,0,0,0,0,0,0,0]');
SELECT count(*) FROM (SELECT rowid FROM idx_cos WHERE v MATCH '[1,0,0,0,0,0,0,0]' AND k = 32) WHERE rowid = 7001;
SELECT count(*) FROM (SELECT rowid FROM idx_cos WHERE v MATCH '[1,0,0,0,0,0,0,0]' AND k = 32) WHERE rowid = 7001;
CREATE VIRTUAL TABLE idx_ip USING GRAPH_INDEX(v FLOAT[8], metric=ip, quantizer=pq, pq_m=4, memory_mode=compact, ef_search=160, brute_force_threshold=0);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 200)
INSERT INTO idx_ip(rowid, v)
SELECT i, '[' || (i%3) || ',' || (i%5) || ',' || (i%7) || ',' ||
                  (i%11) || ',' || (i%13) || ',' || (i%17) || ',' ||
                  (i%19) || ',' || (i%23) || ']' FROM c;
INSERT INTO idx_ip(rowid, v) VALUES (8001, '[100,100,100,100,100,100,100,100]');
SELECT count(*) FROM (SELECT rowid FROM idx_ip WHERE v MATCH '[1,1,1,1,1,1,1,1]' AND k = 32) WHERE rowid = 8001;
SELECT count(*) FROM (SELECT rowid FROM idx_ip WHERE v MATCH '[1,1,1,1,1,1,1,1]' AND k = 32) WHERE rowid = 8001;
CREATE VIRTUAL TABLE idx_disk USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=pq, pq_m=4, memory_mode=compact, m=16, ef_construction=160, ef_search=160, brute_force_threshold=0, graph_memory_limit=20000);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 240)
INSERT INTO idx_disk(rowid, v)
SELECT i, vexdb_f32('[' || i || ',' || (i%7) || ',' || (i%11) || ',' ||
                          (i%13) || ',' || (i%17) || ',' || (i%19) || ',' ||
                          (i%23) || ',' || (i%29) || ']') FROM c;
SELECT count(*) FROM (SELECT rowid FROM idx_disk WHERE v MATCH '[200,4,2,5,13,10,16,26]' AND k = 64) WHERE rowid = 200;
SELECT group_concat(kind, ',') FROM (SELECT DISTINCT kind FROM idx_disk_graph ORDER BY kind);
SELECT count(*) FROM idx_disk_graph WHERE kind = 4;
INSERT INTO idx_disk(rowid, v) VALUES (9100, '[210,0,2,3,8,3,6,10]');
SELECT count(*) FROM (SELECT rowid FROM idx_disk WHERE v MATCH '[210,0,2,3,8,3,6,10]' AND k = 64) WHERE rowid = 9100;
SELECT count(*) FROM idx_disk_graph WHERE kind = 4;
SELECT count(*) FROM (SELECT rowid FROM idx_disk WHERE v MATCH '[210,0,2,3,8,3,6,10]' AND k = 64) WHERE rowid = 9100;
