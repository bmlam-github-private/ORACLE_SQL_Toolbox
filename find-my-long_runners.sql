select *
from  dba_hist_active_sess_history
where 1=1
  and sample_time > to_date( '24.02.26 15:05:17', 'dd.mm.yyyy hh24:mi:ss' )
  and ( session_id, session_serial# ) = ( select sid, serial# from v$session where audsid = sys_context( 'userenv', 'sessionid' ) )
;

