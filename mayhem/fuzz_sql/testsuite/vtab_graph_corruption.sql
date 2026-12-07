CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], metric=l2, ef_search=80);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 100)
INSERT INTO idx(rowid, embedding)
SELECT i, '[' || i || ',' || i || ']' FROM c;
SELECT rowid FROM idx WHERE embedding MATCH '[50,50]' AND k = 1;
UPDATE idx_graph SET data = X'DEADBEEF' WHERE kind = 0;
SELECT rowid, distance FROM idx WHERE embedding MATCH '[50,50]' AND k = 1;
UPDATE idx_graph SET data = X'56585347' WHERE kind = 0;
SELECT rowid FROM idx WHERE embedding MATCH '[77,77]' AND k = 1;
DELETE FROM idx_graph WHERE kind = 4;
SELECT rowid FROM idx WHERE embedding MATCH '[50,50]' AND k = 1;
