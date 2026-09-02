import { common, wantAgent } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { AppConstants } from '../common/AppConstants';

export enum AppNotificationId {
  SYNC = 1100,
  GRADES = 1101,
  SCHEDULE = 1102,
  ELECTRICITY = 1103,
  AUTH = 1104
}

export class NotificationService {
  async ensureEnabled(): Promise<boolean> {
    return await notificationManager.isNotificationEnabled();
  }

  async requestEnable(context: common.UIAbilityContext): Promise<boolean> {
    if (await this.ensureEnabled()) return true;
    try {
      await notificationManager.requestEnableNotification(context);
      return await this.ensureEnabled();
    } catch (error) {
      return false;
    }
  }

  async publish(id: AppNotificationId, title: string, text: string, destination: string,
    semesterId: string = '', courseId: string = ''): Promise<void> {
    try {
      if (!(await this.ensureEnabled())) return;
      const agentInfo: wantAgent.WantAgentInfo = {
        wants: [{
          bundleName: AppConstants.BUNDLE_NAME,
          abilityName: 'EntryAbility',
          parameters: { destination: destination, semesterId: semesterId, courseId: courseId }
        }],
        actionType: wantAgent.OperationType.START_ABILITY,
        requestCode: id,
        actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG, wantAgent.WantAgentFlags.CONSTANT_FLAG]
      };
      const agent = await wantAgent.getWantAgent(agentInfo);
      const request: notificationManager.NotificationRequest = {
        id: id,
        notificationSlotType: notificationManager.SlotType.SOCIAL_COMMUNICATION,
        tapDismissed: true,
        wantAgent: agent,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: { title: title, text: text }
        }
      };
      await notificationManager.publish(request);
    } catch (error) {
      // Notification availability must not roll back a completed data sync.
    }
  }

  async cancelAll(): Promise<void> {
    await notificationManager.cancelAll();
  }
}
