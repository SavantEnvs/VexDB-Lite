CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[3], metric=cosine);
INSERT INTO idx(rowid, embedding) VALUES (1,'[2,0,0]'),(2,'[0,3,0]'),(3,'[1,1,0]');
SELECT rowid, distance FROM idx WHERE embedding MATCH '[100,0,0]' AND k = 3;
SELECT vexdb_cosine_distance('[100,0,0]', '[1,1,0]');
