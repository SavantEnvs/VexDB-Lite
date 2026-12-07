CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], metric=l2);
SELECT count(*) FROM idx;
SELECT rowid FROM idx WHERE embedding MATCH '[1,1]' AND k = 5;
DELETE FROM idx WHERE rowid = 99;
SELECT rowid FROM idx WHERE embedding MATCH NULL AND k = 1;
INSERT INTO idx(rowid, embedding) VALUES (1, '[1,1]');
SELECT rowid FROM idx WHERE embedding MATCH '[1,1]' AND k = 1;
