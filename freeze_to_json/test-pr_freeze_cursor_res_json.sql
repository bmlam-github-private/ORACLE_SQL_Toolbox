SET SERVEROUTPUT ON LONG 4000 LONGCHUNKSIZE   1000 
VAR v_resultset_as_json CLOB
VAR v_meta_as_json CLOB
VAR v_extraction_query CLOB






DECLARE
    v_cursor SYS_REFCURSOR;
BEGIN
    OPEN v_cursor FOR
        SELECT object_name, object_type, object_id, last_ddl_time, timestamp , cast (null as number ) dummy_no
        FROM   user_objects where rownum <= 3
        ;
    pr_freeze_cursor_res_json
      ( pio_ref_cursor=> v_cursor
      , pi_lob_attribut_name=> 'JSON_Ergebnis'
      , po_resultset_as_json=> :v_resultset_as_json 
      , po_rs_meta_as_json => :v_meta_as_json 
      , po_extraction_query=> :v_extraction_query 
      );
   -- 
   long_lobs (pi_remarks => 'CLOBs werden protokolliert'
      , pi_attribut_name_1=> 'JSON_Ergebnis'      , pi_attribut_clob_1    => :v_resultset_as_json 
      , pi_attribut_name_2=> 'Extraktionsabfrage' , pi_attribut_clob_2    => :v_extraction_query 
      );
END;
/

PRINT :v_resultset_as_json 
PRINT :v_extraction_query  