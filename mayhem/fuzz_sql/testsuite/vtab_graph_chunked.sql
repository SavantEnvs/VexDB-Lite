CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[4], metric=l2, ef_search=80, graph_chunk_size=4096);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 100)
INSERT INTO idx(rowid, embedding)
SELECT i, vexdb_f32('[' || i || ',' || i || ',' || i || ',' || i || ']') FROM c;
SELECT rowid FROM idx WHERE embedding MATCH '[42,42,42,42]' AND k = 1;
INSERT INTO idx(idx) VALUES ('ef_search=80');
SELECT count(*) > 1 FROM idx_graph;
SELECT rowid, distance FROM idx WHERE embedding MATCH '[42,42,42,42]' AND k = 1;
SELECT count(*) FROM idx;
