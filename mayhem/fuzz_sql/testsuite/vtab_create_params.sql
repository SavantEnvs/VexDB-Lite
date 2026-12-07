CREATE VIRTUAL TABLE p1 USING GRAPH_INDEX(v FLOAT[8], metric='cosine', m=32, ef_construction=300, ef_search=64);
INSERT INTO p1(rowid, v) VALUES (1, '[1,0,0,0,0,0,0,0]');
SELECT rowid FROM p1 WHERE v MATCH '[1,0,0,0,0,0,0,0]' AND k = 1;
SELECT count(*) FROM sqlite_master WHERE name IN ('p1_config','p1_vectors','p1_graph');
SELECT value FROM p1_config WHERE key = 'm';
SELECT value FROM p1_config WHERE key = 'ef_search';
DROP TABLE p1;
SELECT count(*) FROM sqlite_master WHERE name LIKE 'p1_%';
