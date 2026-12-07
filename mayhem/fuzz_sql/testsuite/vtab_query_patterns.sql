CREATE TABLE docs (id INTEGER PRIMARY KEY, title TEXT);
INSERT INTO docs VALUES (1,'alpha'),(2,'beta'),(3,'gamma');
CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], metric=l2);
INSERT INTO idx(rowid, embedding) VALUES (1,'[0,0]'),(2,'[5,5]'),(3,'[9,9]');
SELECT d.title, k.distance FROM
  (SELECT rowid, distance FROM idx WHERE embedding MATCH '[5,5]' AND k = 2) k
  JOIN docs d ON d.id = k.rowid
ORDER BY k.distance, d.id;
SELECT count(*) FROM (SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 2);
WITH nn AS (SELECT rowid FROM idx WHERE embedding MATCH '[9,9]' AND k = 1)
SELECT title FROM docs WHERE id IN (SELECT rowid FROM nn);
SELECT rowid FROM (SELECT rowid, distance FROM idx WHERE embedding MATCH '[0,0]' AND k = 3)
WHERE distance < 8 ORDER BY rowid;
