CREATE VIRTUAL TABLE a USING GRAPH_INDEX(embedding FLOAT[2], metric=l2);
CREATE VIRTUAL TABLE b USING GRAPH_INDEX(embedding FLOAT[3], metric=cosine);
INSERT INTO a(rowid, embedding) VALUES (1, '[1,1]');
INSERT INTO b(rowid, embedding) VALUES (7, '[1,0,0]');
SELECT rowid FROM a WHERE embedding MATCH '[1,1]' AND k = 1;
SELECT rowid FROM b WHERE embedding MATCH '[2,0,0]' AND k = 1;
DROP TABLE a;
SELECT rowid FROM b WHERE embedding MATCH '[1,0,0]' AND k = 1;
SELECT count(*) FROM sqlite_master WHERE name LIKE 'a_%';
