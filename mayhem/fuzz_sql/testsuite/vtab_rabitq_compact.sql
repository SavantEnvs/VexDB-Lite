CREATE VIRTUAL TABLE bad_compact USING GRAPH_INDEX(v FLOAT[8], memory_mode=compact, quantizer=none);
CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=rabitq, memory_mode=compact, m=16, ef_construction=160, ef_search=160, brute_force_threshold=0);
SELECT value FROM idx_config WHERE key = 'memory_mode';
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 200)
INSERT INTO idx(rowid, v)
SELECT i, vexdb_f32('[' || i || ',' || (i%7) || ',' || (i%11) || ',' ||
                          (i%13) || ',' || (i%17) || ',' || (i%19) || ',' ||
                          (i%23) || ',' || (i%29) || ']') FROM c;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[125,6,4,8,6,11,10,9]' AND k = 64) WHERE rowid = 125;
INSERT INTO idx(rowid, v) VALUES (9001, '[150.25,3,7,7,14,17,12,5]');
SELECT group_concat(kind, ',') FROM (SELECT DISTINCT kind FROM idx_graph ORDER BY kind);
SELECT count(*) FROM idx_graph WHERE kind = 4;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[150.25,3,7,7,14,17,12,5]' AND k = 64) WHERE rowid = 9001;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[150.25,3,7,7,14,17,12,5]' AND k = 64) WHERE rowid = 9001;
INSERT INTO idx(rowid, v) VALUES (9002, '[175.25,0,10,6,5,4,14,1]');
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[175.25,0,10,6,5,4,14,1]' AND k = 64) WHERE rowid = 9002;
CREATE VIRTUAL TABLE idx_disk USING GRAPH_INDEX(v FLOAT[8], metric=l2, quantizer=rabitq, memory_mode=compact, m=16, ef_construction=160, ef_search=160, brute_force_threshold=0, graph_memory_limit=20000);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 300)
INSERT INTO idx_disk(rowid, v)
SELECT i, vexdb_f32('[' || i || ',' || (i%7) || ',' || (i%11) || ',' ||
                          (i%13) || ',' || (i%17) || ',' || (i%19) || ',' ||
                          (i%23) || ',' || (i%29) || ']') FROM c;
SELECT group_concat(kind, ',') FROM (SELECT DISTINCT kind FROM idx_disk_graph ORDER BY kind);
SELECT count(*) FROM (SELECT rowid FROM idx_disk WHERE v MATCH '[250,5,8,3,12,3,20,18]' AND k = 64) WHERE rowid = 250;
INSERT INTO idx_disk(rowid, v) VALUES (9100, '[275.25,2,0,2,3,9,22,14]');
SELECT count(*) FROM (SELECT rowid FROM idx_disk WHERE v MATCH '[275.25,2,0,2,3,9,22,14]' AND k = 64) WHERE rowid = 9100;
SELECT count(*) FROM idx_disk_graph WHERE kind = 4;
SELECT count(*) FROM (SELECT rowid FROM idx_disk WHERE v MATCH '[275.25,2,0,2,3,9,22,14]' AND k = 64) WHERE rowid = 9100;
SELECT count(*) FROM idx;
SELECT count(*) FROM idx_graph WHERE kind = 4;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE v MATCH '[175.25,0,10,6,5,4,14,1]' AND k = 64) WHERE rowid = 9002;
