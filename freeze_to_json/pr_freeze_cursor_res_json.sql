CREATE OR REPLACE PROCEDURE pr_freeze_cursor_res_json (
    pio_ref_cursor            IN OUT  SYS_REFCURSOR
   ,pi_lob_attribut_name      IN      VARCHAR2 
   ,po_resultset_as_json      OUT     CLOB 
   ,po_rs_meta_as_json        OUT     CLOB 
   ,po_extraction_query       OUT     CLOB 
) IS
/*
 * Change History:
 * -------------------------------------------------------------------------
 * Date        Author       Ticket   Description
 * -------------------------------------------------------------------------
 * 2026-12-24  bml                   Incorporated into repo 
 * -------------------------------------------------------------------------
 */  
  chr10             CONSTANT VARCHAR2(30) := chr(10);
  --
  co_js_attr_column_heading   CONSTANT VARCHAR2(30) := 'column_heading';
  co_js_attr_column_data_type CONSTANT VARCHAR2(30) := 'data_type';
  co_js_attr_column_position CONSTANT VARCHAR2(30)  := 'col_position';
  -- 
  co_timestamp_output_format  CONSTANT VARCHAR2(100) := 'YYYY-MM-DD HH24:MI:SS.FF3';
  co_date_output_format       CONSTANT VARCHAR2(100) := 'YYYY-MM-DD HH24:MI:SS';
  v_column_meta_json   CLOB; 

    TYPE typ_col_description_table IS TABLE OF user_tab_columns%ROWTYPE INDEX BY PLS_INTEGER;
    v_tab_col_descr_dd  typ_col_description_table;
    -- 
    v_tab_resultset_meta  cursor_resultset_meta_col;
    -- 
    v_cur_id       INTEGER;
    v_col_cnt      INTEGER;
    v_tab_col_descr_cryptic     DBMS_SQL.DESC_TAB;

    -- Value buffers for common types
    v_str_val      VARCHAR2(32767);
    v_num_val      NUMBER;
    v_date_val     DATE;
    v_ts_val       TIMESTAMP(6);
    v_clob_val     CLOB;
    v_json_output  CLOB;
    -- 
    FUNCTION double_quote 
    ( pi_text   IN VARCHAR2 
    ) RETURN VARCHAR2
    AS 
    BEGIN 
      RETURN '"'||pi_text||'"';
    END double_quote;
    -- 
    PROCEDURE pr_process_metadata 
    ( pi_col_cnt          IN  INTEGER 
     ,po_meta_as_json     OUT CLOB 
     ,po_tab_meta         OUT cursor_resultset_meta_col
    ) 
    AS 
      v_column_json_record VARCHAR2(4000 CHAR);
      v_tab_meta          cursor_resultset_meta_col := cursor_resultset_meta_col();
      v_rec_meta          cursor_resultset_meta_rec;
    BEGIN 
      DBMS_OUTPUT.PUT_LINE('=== Column Metadata ===');
      FOR i IN 1 .. pi_col_cnt LOOP
        v_rec_meta := cursor_resultset_meta_rec
          ( column_heading    => NULL 
           ,column_data_type  => NULL 
           ,column_pos        => NULL 
           );
        v_tab_col_descr_dd( i ).column_name := v_tab_col_descr_cryptic( i ).col_name;
        v_tab_col_descr_dd( i ).data_type :=
          CASE v_tab_col_descr_cryptic( i ).col_type 
          WHEN    1 THEN 'VARCHAR2'
          WHEN    2 THEN 'NUMBER'
          WHEN   12 THEN 'DATE'
          WHEN   96 THEN 'CHAR'
          WHEN  112 THEN 'CLOB'
          WHEN  180 THEN 'TIMESTAMP'
          WHEN  181 THEN 'TIMESTAMP WITH TZ'
          WHEN  231 THEN 'TIMESTAMP WITH LOCAL TZ'
          ELSE ' WHAT? '
          END
          ;
        DBMS_OUTPUT.PUT_LINE(
            'Pos ' || i ||
            ' | Name: '     || v_tab_col_descr_cryptic(i).col_name ||
            ' | TypeCode: ' || v_tab_col_descr_cryptic(i).col_type ||
            ' | Type: '     || v_tab_col_descr_dd(i).data_type ||
            ' | MaxLen: '   || v_tab_col_descr_cryptic(i).col_max_len ||
            ' | Prec: '     || v_tab_col_descr_cryptic(i).col_precision ||
            ' | Scale: '    || v_tab_col_descr_cryptic(i).col_scale
        );
        -- 
        v_column_json_record := double_quote ( co_js_attr_column_heading )  ||': '||double_quote (  fn_escape_str_4_json ( v_tab_col_descr_cryptic(i).col_name ) );
        v_column_json_record := ', '||double_quote ( co_js_attr_column_position ) ||': '||to_char (  i  );
        -- Objekttyp richtig befüllen 
        v_rec_meta.column_heading   := v_tab_col_descr_dd( i ).column_name;
        v_rec_meta.column_data_type := v_tab_col_descr_dd( i ).data_type;
        v_rec_meta.column_pos       := i;
        -- 3. Define column buffers based on Oracle internal type code
        CASE 
            WHEN v_tab_col_descr_cryptic(i).col_type IN 
              ( 1 /* VARCHAR2 */ 
              ,96 /* CHAR */
              )
            THEN
                DBMS_SQL.DEFINE_COLUMN(v_cur_id, i, v_str_val, 32767);
                --
                v_column_json_record := v_column_json_record 
                  ||',' ||double_quote( co_js_attr_column_data_type )
                  ||':' ||double_quote( 'VARCHAR' )
                  ;
            WHEN v_tab_col_descr_cryptic(i).col_type IN 
              ( 2 /* NUMBER */ 
              )
            THEN
                DBMS_SQL.DEFINE_COLUMN(v_cur_id, i, v_num_val);
                -- 
                v_column_json_record := v_column_json_record 
                  ||',' ||double_quote( co_js_attr_column_data_type )
                  ||':' ||double_quote( 'NUMBER' )
                  ;
            WHEN v_tab_col_descr_cryptic(i).col_type IN 
              ( 12 /* DATE */ 
              ) 
            THEN
                DBMS_SQL.DEFINE_COLUMN(v_cur_id, i, v_date_val);
                -- 
                v_column_json_record := v_column_json_record 
                  ||',' ||double_quote( co_js_attr_column_data_type )
                  ||':' ||double_quote( 'DATE' )
                  ;
            WHEN v_tab_col_descr_cryptic(i).col_type IN 
              ( 180 /* TIMESTAMP */ 
               ,181 /* TIMESTAMP WITH TZ */ 
               ,231 /* TIMESTAMP WITH LOCAL TZ */ 
               )
            THEN
                DBMS_SQL.DEFINE_COLUMN(v_cur_id, i, v_ts_val);
                -- 
                v_column_json_record := v_column_json_record 
                  ||',' ||double_quote( co_js_attr_column_data_type )
                  ||':' ||double_quote( 'TIMESTAMP' )
                  ;
            WHEN v_tab_col_descr_cryptic(i).col_type IN 
              ( 112 /* CLOB */ 
              )
            THEN
                DBMS_SQL.DEFINE_COLUMN(v_cur_id, i, v_clob_val);
            ELSE
                -- Fallback to string representation for other types
                DBMS_SQL.DEFINE_COLUMN(v_cur_id, i, v_str_val, 32767);
                -- 
                v_column_json_record := v_column_json_record 
                  ||',' ||double_quote( co_js_attr_column_data_type )
                  ||':' ||double_quote( 'VARCHAR' )
                  ;
        END CASE;
        --
        v_column_json_record := v_column_json_record ||'}'|| chr10 ;
        v_column_meta_json := CASE WHEN i > 1 THEN v_column_meta_json ||',' END
            ||v_column_json_record 
            ;
        v_tab_meta.extend; v_tab_meta( v_tab_meta.last ) := v_rec_meta;
        -- 
      END LOOP;
      -- 
      v_column_meta_json := '['||chr10 
        ||v_column_meta_json
        ||']'
        ;
      po_meta_as_json := v_column_meta_json;
      po_tab_meta     := v_tab_meta;
      -- 
    END pr_process_metadata;
    -- 
    PROCEDURE pr_build_json 
    ( pi_cursor_id    IN INTEGER 
     ,pi_col_cnt      IN INTEGER 
     ,po_json         OUT CLOB 
    ) 
    AS 
      co_str_max_len  CONSTANT PLS_INTEGER := 1000;
      co_curly_open     CONSTANT VARCHAR2(1) := '{';
      co_curly_close    CONSTANT VARCHAR2(1) := '}';
      co_square_open    CONSTANT VARCHAR2(1) := '[';
      co_square_close   CONSTANT VARCHAR2(1) := ']';
      v_status       INTEGER;
      v_row_num      PLS_INTEGER := 0;
      v_record         VARCHAR2(32767);
      v_cell_str     VARCHAR2(10000);
    BEGIN 
      LOOP
        v_status := DBMS_SQL.FETCH_ROWS(pi_cursor_id);
        EXIT WHEN v_status = 0;

        v_row_num := v_row_num + 1;
        -- 
        FOR col_ix IN 1 .. pi_col_cnt LOOP
            CASE 
              WHEN v_tab_col_descr_cryptic(col_ix).col_type IN 
                ( 1 /* VARCHAR2 */ 
                ,96 /* CHAR */
                )
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, col_ix, v_str_val);
                    v_cell_str := '"'||fn_escape_str_4_json( v_str_val )||'"';
              WHEN v_tab_col_descr_cryptic(col_ix).col_type IN 
                ( 2 /* NUMBER */ 
                )
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, col_ix, v_num_val);
                    v_cell_str := TO_CHAR(v_num_val);
              WHEN v_tab_col_descr_cryptic(col_ix).col_type IN 
                ( 12 /* DATE */ 
                ) 
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, col_ix, v_date_val);
                    v_cell_str := '"'||TO_CHAR(v_date_val, co_date_output_format)||'"';
              WHEN v_tab_col_descr_cryptic(col_ix).col_type IN 
                ( 180 /* TIMESTAMP */ 
                 ,181 /* TIMESTAMP WITH TZ */ 
                 ,231 /* TIMESTAMP WITH LOCAL TZ */ 
                 )
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, col_ix, v_ts_val);
                    v_cell_str := '"'||TO_CHAR(v_ts_val, co_timestamp_output_format)||'"';
              WHEN v_tab_col_descr_cryptic(col_ix).col_type IN 
                ( 112 /* CLOB */ 
                )
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, col_ix, v_clob_val);
                    v_cell_str := '"'||fn_escape_str_4_json( SUBSTR(v_clob_val, 1, co_str_max_len) ) || CASE WHEN dbms_lob.getlength( v_clob_val) > co_str_max_len THEN '..' END ||'"';
              ELSE
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, col_ix, v_str_val);
                    v_cell_str := '"'||fn_escape_str_4_json( v_str_val )||'"';
            END CASE;

            v_record := 
                CASE 
                WHEN col_ix = 1 THEN co_curly_open 
                ELSE 
                  v_record
                  || chr(10)||'  ,'
                END 
                ||'"'||v_tab_col_descr_cryptic(col_ix).col_name 
                || '": ' 
                || NVL( v_cell_str, 'NULL' )
                || CASE WHEN col_ix = pi_col_cnt THEN co_curly_close END 
                  ;
                --
        END LOOP;
        -- 
        IF v_row_num = 1 THEN 
          po_json := '['||v_record ;
        ELSE 
          po_json := po_json ||chr(10)||',' || v_record ;
        END IF;
    END LOOP;   -- over records 
    --
    po_json := po_json ||']';
  END pr_build_json;
  -- 
  PROCEDURE pr_dump_to_console 
    ( pi_cursor_id    IN INTEGER 
     ,pi_col_cnt      IN INTEGER 
    ) 
    AS 
      v_status       INTEGER;
      v_row_num      PLS_INTEGER := 0;
      v_line         VARCHAR2(32767);
      v_cell_str     VARCHAR2(4000);
    BEGIN 
    -- Create temporary CLOB if any column is a CLOB
    DBMS_LOB.CREATETEMPORARY(v_clob_val, TRUE);

    -- 4. Fetch rows and extract column values
    DBMS_OUTPUT.PUT_LINE('=== Row Values ===');
    LOOP
        v_status := DBMS_SQL.FETCH_ROWS(pi_cursor_id);
        EXIT WHEN v_status = 0;

        v_row_num := v_row_num + 1;
        v_line    := 'Row ' || v_row_num || ': ';

        FOR i IN 1 .. pi_col_cnt LOOP
            CASE 
              WHEN v_tab_col_descr_cryptic(i).col_type IN 
                ( 1 /* VARCHAR2 */ 
                ,96 /* CHAR */
                )
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, i, v_str_val);
                    v_cell_str := v_str_val;
              WHEN v_tab_col_descr_cryptic(i).col_type IN 
                ( 2 /* NUMBER */ 
                )
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, i, v_num_val);
                    v_cell_str := TO_CHAR(v_num_val);
              WHEN v_tab_col_descr_cryptic(i).col_type IN 
                ( 12 /* DATE */ 
                ) 
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, i, v_date_val);
                    v_cell_str := TO_CHAR(v_date_val, 'YYYY-MM-DD HH24:MI:SS');
              WHEN v_tab_col_descr_cryptic(i).col_type IN 
                ( 180 /* TIMESTAMP */ 
                 ,181 /* TIMESTAMP WITH TZ */ 
                 ,231 /* TIMESTAMP WITH LOCAL TZ */ 
                 )
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, i, v_ts_val);
                    v_cell_str := TO_CHAR(v_ts_val, 'YYYY-MM-DD HH24:MI:SS.FF3');
              WHEN v_tab_col_descr_cryptic(i).col_type IN 
                ( 112 /* CLOB */ 
                )
              THEN
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, i, v_clob_val);
                    v_cell_str := SUBSTR(v_clob_val, 1, 200);
                ELSE
                    DBMS_SQL.COLUMN_VALUE(pi_cursor_id, i, v_str_val);
                    v_cell_str := v_str_val;
            END CASE;

            v_line := v_line || v_tab_col_descr_cryptic(i).col_name || '=' || NVL(v_cell_str, 'NULL');
            IF i < pi_col_cnt THEN
                v_line := v_line || ', ';
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(v_line);
    END LOOP;

  END pr_dump_to_console;
  -- 
  PROCEDURE pr_build_json_thaw
  ( pi_tab_columns      IN  cursor_resultset_meta_col  
   ,po_extraction_query OUT CLOB 
   ) 
  AS 
    co_columns_per_line             CONSTANT INTEGER := 5;
    co_pad_len_column_json_spec     CONSTANT INTEGER := 2;
    co_extraction_query_template    CONSTANT LONG := 
 q'{
SELECT <src_column_list>
FROM <clob_table> ct 
CROSS JOIN 
JSON_TABLE ( ct.<clob_column> 
    , '$[*]'
     COLUMNS 
       ( <json_column_specs>
       )
   )
WHERE <filter_clob_table_to_1_row>
}';
    v_select_columns      VARCHAR2( 4000 CHAR );
    v_json_column_specs   VARCHAR2( 4000 CHAR );
    v_where_filter        VARCHAR2( 4000 CHAR );
    v_thaw_json_select    CLOB;
  BEGIN 
    -- 
    SELECT listagg ( 
                c.column_heading ||' '
                || CASE 
                    WHEN c.column_data_type = 'DATE'                 THEN 'VARCHAR2(20)'
                    WHEN c.column_data_type = 'TIMESTAMP'            THEN 'VARCHAR2(60)'
                    WHEN c.column_data_type = 'NUMBER'               THEN 'NUMBER (38)' 
                    WHEN c.column_data_type = 'CHAR'                 THEN 'VARCHAR2 (4000)' 
                    WHEN c.column_data_type = 'VARCHAR2'             THEN 'VARCHAR2 (4000)' 
                   END 
                ||' PATH ''$.'||c.column_heading||''''
                , chr10||lpad(' ', co_pad_len_column_json_spec - 1, ' ')||', ' ) WITHIN GROUP (ORDER BY c.column_pos )
            ,lower( listagg( column_heading||CASE WHEN c.column_pos > co_columns_per_line AND mod(c.column_pos, co_columns_per_line) = 0 THEN chr10 END
                                , ', ')  WITHIN GROUP (ORDER BY c.column_pos ) )
      INTO v_json_column_specs 
          ,v_select_columns 
      FROM TABLE ( pi_tab_columns ) c 
      ;
      --
      v_where_filter := 'ct.id = :lob_id' ; 
      v_thaw_json_select  := co_extraction_query_template;
      FOR r_replace IN ( 
        SELECT 'xx' var_name, 'xx' var_value                        FROM dual 
        UNION ALL SELECT '<clob_table>',                  'log_table_with_clob'  FROM dual 
        UNION ALL SELECT '<clob_column>',                 'clob_content'                       FROM dual 
        UNION ALL SELECT '<json_column_specs>',           v_json_column_specs                   FROM dual 
        UNION ALL SELECT '<src_column_list>',             v_select_columns                      FROM dual 
        UNION ALL SELECT '<filter_clob_table_to_1_row>',  v_where_filter                        FROM dual 
      ) LOOP 
        v_thaw_json_select  := replace ( v_thaw_json_select , r_replace.var_name, r_replace.var_value );
      END LOOP;
      -- 
      po_extraction_query := v_thaw_json_select ;
  END pr_build_json_thaw; 
-- ===================================================================================
BEGIN
    IF NOT pio_ref_cursor%ISOPEN THEN
        RAISE_APPLICATION_ERROR(-20001, 'pio_ref_cursor must be an open cursor.');
    END IF;

--ALTER SESSION SET NLS_TIMESTAMP_FORMAT = 'YYYY-MM-DD HH24:MI:SS.FF3';
--ALTER SESSION SET NLS_TIMESTAMP_TZ_FORMAT = 'YYYY-MM-DD HH24:MI:SS.FF3 TZR';

    -- 1. Convert SYS_REFCURSOR into a DBMS_SQL cursor ID
    --    Ownership transfers to DBMS_SQL; do not CLOSE pio_ref_cursor afterwards.
    v_cur_id := DBMS_SQL.TO_CURSOR_NUMBER(pio_ref_cursor);

    -- 2. Describe columns (name, type, max length, precision, scale)
    DBMS_SQL.DESCRIBE_COLUMNS(v_cur_id, v_col_cnt, v_tab_col_descr_cryptic);
    -- Create temporary CLOB if any column is a CLOB
    DBMS_LOB.CREATETEMPORARY(v_clob_val, TRUE);
    -- 
    pr_process_metadata ( pi_col_cnt=> v_col_cnt
     ,po_meta_as_json    => po_rs_meta_as_json
     ,po_tab_meta     => v_tab_resultset_meta
    );
    -- 
   pr_build_json_thaw
     ( pi_tab_columns      => v_tab_resultset_meta
      ,po_extraction_query => po_extraction_query
      );
   pr_build_json ( pi_cursor_id=> v_cur_id, pi_col_cnt=> v_col_cnt
          ,po_json => v_json_output 
        );
      po_resultset_as_json := v_json_output;
    -- 
    DBMS_LOB.FREETEMPORARY(v_clob_val);
    -- 
    DBMS_SQL.CLOSE_CURSOR(v_cur_id);

EXCEPTION
    WHEN OTHERS THEN
        IF DBMS_LOB.ISOPEN(v_clob_val) = 1 THEN
            DBMS_LOB.FREETEMPORARY(v_clob_val);
        END IF;
        IF DBMS_SQL.IS_OPEN(v_cur_id) THEN
            DBMS_SQL.CLOSE_CURSOR(v_cur_id);
        END IF;
        RAISE;
END ;
/
show errors 


