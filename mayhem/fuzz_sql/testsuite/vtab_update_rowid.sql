CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], metric=l2);
INSERT INTO idx(rowid, embedding) VALUES (1,'[1,1]'),(2,'[5,5]');
UPDATE idx SET rowid = 100 WHERE rowid = 1;
SELECT rowid FROM idx WHERE embedding MATCH '[1,1]' AND k = 1;
UPDATE idx SET embedding = '[9,9]' WHERE rowid = 100;
SELECT rowid FROM idx WHERE embedding MATCH '[9,9]' AND k = 1;
SELECT count(*) FROM idx;
