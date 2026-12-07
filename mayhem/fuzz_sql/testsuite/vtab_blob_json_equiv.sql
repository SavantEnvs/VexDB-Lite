CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[3], metric=l2);
INSERT INTO idx(rowid, embedding) VALUES (1, '[1.5, -2.25, 0]');
INSERT INTO idx(rowid, embedding) VALUES (2, vexdb_f32('[1.5, -2.25, 0]'));
SELECT rowid, distance FROM idx WHERE embedding MATCH vexdb_f32('[1.5, -2.25, 0]') AND k = 2;
SELECT count(DISTINCT hex(vec)) FROM idx_vectors;
