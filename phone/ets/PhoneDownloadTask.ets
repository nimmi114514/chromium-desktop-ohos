import { common } from '@kit.AbilityKit';
import wantAgent, { WantAgent } from '@ohos.app.ability.wantAgent';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import notificationManager from '@ohos.notificationManager';

// Chromium retains the network request, cookies, file reservation and resume
// state. One continuous task covers all active transfers for the UIAbility.
export class PhoneDownloadTask {
  private context: common.UIAbilityContext;
  private notify: (message: string) => void;
  private task?: backgroundTaskManager.ContinuousTaskNotification;
  private agent?: WantAgent;
  private count: number = 0;
  private received: number = 0;
  private total: number = 0;
  private pending: boolean = false;
  private busy: boolean = false;
  private blocked: boolean = false;
  private disposed: boolean = false;
  private retry: number = -1;
  private failures: number = 0;
  private cancelled = (info: backgroundTaskManager.ContinuousTaskCancelInfo): void => {
    if (!this.task || this.task.continuousTaskId !== info.id) { return; }
    this.task = undefined;
    this.blocked = this.count > 0;
  };

  constructor(context: common.UIAbilityContext, notify: (message: string) => void) {
    this.context = context;
    this.notify = notify;
    try { backgroundTaskManager.on('continuousTaskCancel', this.cancelled); } catch {}
  }

  update(count: number, received: number, total: number): void {
    if (this.disposed) { return; }
    if (count === 0 || count > this.count) { this.blocked = false; }
    this.count = count;
    this.received = received;
    this.total = total;
    this.schedule();
  }

  foreground(): void {
    if (!this.disposed && this.count > 0 && !this.task) {
      this.blocked = false;
      this.schedule();
    }
  }

  dispose(): void {
    this.disposed = true;
    try { backgroundTaskManager.off('continuousTaskCancel', this.cancelled); } catch {}
    this.count = 0;
    this.schedule();
  }

  private schedule(): void {
    this.pending = true;
    if (!this.busy) { this.reconcile(); }
  }

  // Serialize start/publish/stop. In particular, a small download can finish
  // while the system is still returning the task's notification ID.
  private async reconcile(): Promise<void> {
    this.busy = true;
    try {
      while (this.pending) {
        this.pending = false;
        if (this.count <= 0) {
          if (this.task) {
            try {
              await backgroundTaskManager.stopBackgroundRunning(this.context);
              this.task = undefined;
              this.failures = 0;
            } catch {
              if (this.task && ++this.failures <= 3) {
                clearTimeout(this.retry);
                this.retry = setTimeout(() => this.schedule(), 1000 * this.failures);
              }
            }
          }
          continue;
        }
        if (this.blocked) { continue; }
        if (!this.task) {
          try {
            if (!this.agent) {
              const info: wantAgent.WantAgentInfo = {
                wants: [{bundleName:this.context.abilityInfo.bundleName,
                  abilityName:this.context.abilityInfo.name, parameters:{phoneDownloads:true}}],
                operationType: wantAgent.OperationType.START_ABILITY,
                requestCode: 15801,
                wantAgentFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
              };
              this.agent = await wantAgent.getWantAgent(info);
            }
            if (!this.count) { continue; }
            this.task = await backgroundTaskManager.startBackgroundRunning(
              this.context, ['dataTransfer'], this.agent);
            this.failures = 0;
          } catch {
            if (this.count > 0) {
              this.blocked = true;
              this.notify('无法启用后台下载，请保持 Chromium 在前台');
            }
            continue;
          }
        }
        if (!this.count || !this.task) { continue; }
        this.pending = false;
        const title = this.count === 1 ? 'Chromium 正在下载文件' : 'Chromium 正在下载 ' + this.count + ' 个文件';
        const percent = this.total > 0 ? Math.min(99, Math.floor(100 * this.received / this.total)) : 0;
        const detail = (this.total > 0 ? percent + '% · ' : '') +
          '已下载 ' + (this.received / 1048576).toFixed(1) + ' MB';
        const request: notificationManager.NotificationRequest = {
          id: this.task.notificationId,
          wantAgent: this.agent,
          notificationSlotType: notificationManager.SlotType.LIVE_VIEW,
          content: {
            notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_SYSTEM_LIVE_VIEW,
            systemLiveView: { typeCode: 8, title, text: detail }
          },
          template: { name: 'downloadTemplate', data: { title, fileName: detail, progressValue: percent } }
        };
        try {
          await notificationManager.publish(request);
          this.failures = 0;
        } catch {
          // Do not create a second notification or ask for permission again.
          if (this.count && ++this.failures === 1) { this.notify('无法更新系统下载通知'); }
        }
      }
    } finally { this.busy = false; }
  }
}
