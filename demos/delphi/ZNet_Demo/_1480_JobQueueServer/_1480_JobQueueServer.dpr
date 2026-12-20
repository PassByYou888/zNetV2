program _1480_JobQueueServer;

{ 1480 - server side of the job-queue pair. 第十九轮：作业队列。

  独立可执行：从 V:\Binary 直接双击即可，没有命令行参数。
  配对的另一半是 1481，端口 10400，点击顺序写在本目录的窗体单元注释里。 }

uses
  Vcl.Forms,
  _1480_JobQueueServerForm in '_1480_JobQueueServerForm.pas' {FormJobQueueServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1480 作业队列服务端';
  Application.CreateForm(TFormJobQueueServer, FormJobQueueServer);
  Application.Run;
end.
