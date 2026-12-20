program _1493_LoadServer;
{$APPTYPE CONSOLE}
{ Headless CrossSocket server used by the load lab.

  Args: [port] [run_seconds] [max_connections]
    port         default 21980
    run_seconds  default 60, 0 = run until the process is killed
    max_connections default 200000 (framework default is 20000)

  Prints one line per second with accepted / active / peak / handles so the
  acceptance rate and the connection ceiling can be read straight off the log
  instead of being inferred from a task manager screenshot. }

uses
  SysUtils,
  _1493_LoadServerMain in '_1493_LoadServerMain.pas';

var
  Port, RunSeconds, MaxConn: Integer;
begin
  Port := StrToIntDef(ParamStr(1), 21980);
  RunSeconds := StrToIntDef(ParamStr(2), 60);
  MaxConn := StrToIntDef(ParamStr(3), 200000);
  Halt(RunLoadServer(Port, RunSeconds, MaxConn));
end.
