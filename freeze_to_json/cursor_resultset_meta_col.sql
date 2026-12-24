CREATE OR REPLACE FORCE TYPE cursor_resultset_meta_rec IS OBJECT 
   ( column_heading   VARCHAR2(200 CHAR) 
    ,column_data_type VARCHAR2(30) 
    ,column_pos       NUMBER 
   );
/

CREATE OR REPLACE TYPE cursor_resultset_meta_col IS TABLE OF cursor_resultset_meta_rec ;
/

