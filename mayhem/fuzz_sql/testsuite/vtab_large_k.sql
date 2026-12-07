CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], metric=l2);
INSERT INTO idx(rowid, embedding) VALUES (1,'[0,0]'),(2,'[1,0]'),(3,'[2,0]');
SELECT count(*) FROM (SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 1000);
SELECT rowid FROM idx WHERE embedding MATCH '[1.9,0]' AND k = 1;
