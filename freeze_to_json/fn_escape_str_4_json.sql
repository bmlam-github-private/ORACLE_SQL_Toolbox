CREATE OR REPLACE FUNCTION fn_escape_str_4_json (
      p_str IN CLOB
  ) RETURN CLOB
  IS
    co_backslash  CONSTANT VARCHAR2(1) := chr(92);
      v_result CLOB;
  BEGIN
      IF p_str IS NULL THEN
          RETURN NULL;
      END IF;

      -- Escape backslash first so later replacements do not double-escape it
      v_result := REPLACE(p_str,    co_backslash,  co_backslash||co_backslash);
      v_result := REPLACE(v_result, '"',     co_backslash||'"');
      v_result := REPLACE(v_result, CHR(8),  co_backslash||'b');
      v_result := REPLACE(v_result, CHR(9),  co_backslash||'t');
      v_result := REPLACE(v_result, CHR(10), co_backslash||'n');
      v_result := REPLACE(v_result, CHR(12), co_backslash||'f');
      v_result := REPLACE(v_result, CHR(13), co_backslash||'r');

      -- Escape any remaining ASCII control characters (0x00 - 0x1F)
      -- v_result := REGEXP_REPLACE(
      --     v_result,
      --     '([\x00-\x1F])',
      --     '\u00' || LPAD(TO_CHAR(ASCII('\1'), 'FM0X'), 2, '0')
      -- );

      RETURN v_result;
END;  
/
show errors 

