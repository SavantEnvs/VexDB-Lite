CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], category TEXT, metric=l2);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 100)
INSERT INTO idx(rowid, embedding, category)
SELECT i, vexdb_f32('[' || i || ',0]'), CASE WHEN i%2=0 THEN 'even' ELSE 'odd' END FROM c;
SELECT rowid FROM idx WHERE embedding MATCH '[50,0]' AND k = 1;
INSERT INTO idx(idx) VALUES ('ef_search=40');
DELETE FROM idx WHERE rowid = 1;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 3 ORDER BY distance;
SELECT count(*) > 0 FROM idx_graph;
DELETE FROM idx WHERE rowid = 2;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 3 AND category = 'even' ORDER BY distance;
UPDATE idx SET embedding = vexdb_f32('[0.25,0]') WHERE rowid = 50;
SELECT rowid, distance FROM idx WHERE embedding MATCH '[0,0]' AND k = 2 ORDER BY distance;
SELECT rowid FROM idx WHERE embedding MATCH '[50,0]' AND k = 2 ORDER BY distance, rowid;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 3 ORDER BY distance;
INSERT INTO idx(rowid, embedding, category) VALUES (1, vexdb_f32('[0.5,0]'), 'odd');
SELECT rowid, distance FROM idx WHERE embedding MATCH '[0,0]' AND k = 2 ORDER BY distance;
DELETE FROM idx WHERE rowid >= 3 AND rowid <= 22;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 3 ORDER BY distance;
SELECT count(*) FROM idx;
