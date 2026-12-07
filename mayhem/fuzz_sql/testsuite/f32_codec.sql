SELECT vexdb_vector_to_json(vexdb_f32('[1.5, -2.25, 0]'));
SELECT length(vexdb_f32('[1,2,3]'));
SELECT hex(vexdb_f32('[1]'));
SELECT vexdb_l2_distance(vexdb_f32('[1,2,3]'), '[1,2,3]');
SELECT vexdb_f32(NULL);
SELECT vexdb_f32('not json');
SELECT vexdb_f32(x'010203');
