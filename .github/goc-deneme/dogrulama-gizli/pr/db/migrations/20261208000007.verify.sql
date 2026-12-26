-- geçer
SELECT CASE WHEN (SELECT count(*) FROM users WHERE note = 'it''s; from -- x') = 1 THEN 1 ELSE 0 END -- ;
;
