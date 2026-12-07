CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], metric=l2, ef_search=80);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 64)
INSERT INTO idx(rowid, embedding)
SELECT i, '[' || i || ',' || i || ']' FROM c;
SELECT rowid FROM idx WHERE embedding MATCH '[10,10]' AND k = 1;
WITH RECURSIVE c(i) AS (SELECT 65 UNION ALL SELECT i+1 FROM c WHERE i < 100)
INSERT INTO idx(rowid, embedding)
SELECT i, '[' || i || ',' || i || ']' FROM c;
SELECT rowid FROM idx WHERE embedding MATCH '[10,10]' AND k = 1;
SELECT rowid, distance FROM idx WHERE embedding MATCH '[80,80]' AND k = 3;
INSERT INTO idx(rowid, embedding) VALUES (500, '[500,500]');
SELECT rowid FROM idx WHERE embedding MATCH '[500,500]' AND k = 1;
DELETE FROM idx WHERE rowid = 80;
SELECT rowid FROM idx WHERE embedding MATCH '[80,80]' AND k = 2;
