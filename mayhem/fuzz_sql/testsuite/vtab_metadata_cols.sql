CREATE VIRTUAL TABLE idx USING GRAPH_INDEX(embedding FLOAT[2], category TEXT, year INTEGER, metric=l2);
INSERT INTO idx(rowid, embedding, category, year) VALUES
  (1, '[0,0]', 'a', 2020),
  (2, '[1,0]', 'b', 2021),
  (3, '[2,0]', 'a', 2022),
  (4, '[3,0]', 'b', 2023),
  (5, '[4,0]', NULL, NULL);
SELECT rowid, category, year FROM idx ORDER BY rowid;
SELECT rowid, category FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND category = 'a' ORDER BY distance;
SELECT rowid, distance FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND year >= 2022 ORDER BY distance;
UPDATE idx SET category = 'c' WHERE rowid = 1;
SELECT rowid FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND category = 'c';
SELECT category FROM idx_vectors WHERE rowid = 1;
SELECT rowid, category, year FROM idx WHERE embedding MATCH '[0,0]' AND k = 5 AND category = 'b' ORDER BY distance;
CREATE VIRTUAL TABLE bad1 USING GRAPH_INDEX(category TEXT, embedding FLOAT[2]);
CREATE VIRTUAL TABLE bad2 USING GRAPH_INDEX(embedding FLOAT[2], payload BLOB);
