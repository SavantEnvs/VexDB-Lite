CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], metric=l2);
INSERT INTO idx(rowid, embedding) VALUES (1,'[0,0]'),(2,'[1,0]'),(3,'[2,0]'),(4,'[3,0]');
SELECT rowid, distance FROM idx WHERE embedding MATCH '[0,0]' ORDER BY distance LIMIT 2;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 1 ORDER BY distance LIMIT 3;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]';
