CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], category TEXT, year INTEGER, metric=l2);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 200)
INSERT INTO idx(rowid, embedding, category, year)
SELECT i, vexdb_f32('[' || i || ',0]'),
       CASE WHEN i % 2 = 0 THEN 'even' ELSE 'odd' END,
       2000 + (i % 5)
FROM c;
SELECT rowid, distance FROM idx WHERE embedding MATCH '[0,0]' AND k = 10 AND category = 'even' ORDER BY distance;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 3 AND category = 'odd' AND year = 2001 ORDER BY distance;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 3 AND category = 'even' AND year = 2003 ORDER BY distance;
SELECT count(*) FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND category = 'nope';
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND category = 'even' ORDER BY distance LIMIT 4;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 10 AND category = 'even' AND year >= 2003 ORDER BY distance;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND year >= 2003 ORDER BY distance;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 4 AND year >= 2001 AND year <= 2002 ORDER BY distance;
SELECT count(*) FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND year > 2004;
UPDATE idx SET category = 'odd' WHERE rowid = 2;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND category = 'even' ORDER BY distance;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND category = 'even' ORDER BY distance;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 2 AND category = 'odd' ORDER BY distance;
