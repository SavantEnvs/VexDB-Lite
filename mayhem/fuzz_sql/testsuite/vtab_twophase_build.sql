CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[16], metric=l2, ef_construction=64, graph_memory_limit=20000);
WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i < 1100)
INSERT INTO idx(rowid, embedding)
SELECT i, vexdb_f32('[' || i || ',0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]') FROM c;
SELECT count(DISTINCT kind) FROM idx_graph;
SELECT rowid, distance FROM idx WHERE embedding MATCH '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]' AND k = 3 ORDER BY distance;
SELECT rowid, distance FROM idx WHERE embedding MATCH '[1100,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]' AND k = 1;
SELECT rowid FROM idx WHERE embedding MATCH '[1024,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]' AND k = 5 ORDER BY distance, rowid;
SELECT rowid FROM idx WHERE embedding MATCH '[1050,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]' AND k = 3 ORDER BY distance, rowid;
