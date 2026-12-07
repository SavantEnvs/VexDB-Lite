CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], metric=l2);
INSERT INTO idx(rowid, embedding) VALUES (2,'[2,2]'),(1,'[1,1]'),(3,'[3,3]');
SELECT rowid FROM idx;
SELECT rowid, vexdb_vector_to_json(embedding) FROM idx WHERE rowid = 2;
SELECT count(*) FROM idx WHERE distance IS NULL;
