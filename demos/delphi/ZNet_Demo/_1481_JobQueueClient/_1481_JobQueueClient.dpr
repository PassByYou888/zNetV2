program _1481_JobQueueClient;

{ 1481 - client side of the job-queue pair. 第十九轮：作业队列。

  独立可执行：从 V:\Binary 直接双击即可，没有命令行参数。
  配对的另一半是 1480，端口 10400，点击顺序写在本目录的窗体单元注释里。 }

uses
  Vcl.Forms,
  _1481_JobQueueClientForm in '_1481_JobQueueClientForm.pas' {FormJobQueueClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1481 作业队列控制台';
  Application.CreateForm(TFormJobQueueClient, FormJobQueueClient);
  Application.Run;
end.
