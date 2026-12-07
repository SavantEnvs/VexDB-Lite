SELECT vexdb_version() LIKE 'vexdb-lite % sqlite extension%';
SELECT vexdb_l2_distance('[1]','[2]') IS NOT NULL,
       vexdb_cosine_distance('[1,0]','[0,1]') IS NOT NULL,
       vexdb_inner_product('[1]','[2]') IS NOT NULL,
       vexdb_negative_inner_product('[1]','[2]') IS NOT NULL,
       length(vexdb_f32('[1]')) = 4,
       vexdb_vector_to_json(vexdb_f32('[7]')) = '[7]';
CREATE VIRTUAL TABLE v USING GRAPH_INDEX(embedding FLOAT[2], metric=l2);
SELECT type, count(*) FROM sqlite_master WHERE name = 'v' OR name LIKE 'v_%' GROUP BY type ORDER BY type;
