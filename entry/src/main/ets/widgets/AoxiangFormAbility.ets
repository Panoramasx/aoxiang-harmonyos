import { Want } from '@kit.AbilityKit';
import { formBindingData, FormExtensionAbility, formInfo } from '@kit.FormKit';

class CardBinding {
  value: string = '打开翱翔助手同步';
  loggedIn: boolean = false;
}

export default class AoxiangFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    return formBindingData.createFormBindingData(new CardBinding());
  }
  onUpdateForm(formId: string): void {
  }
  onRemoveForm(formId: string): void {
  }
  onFormEvent(formId: string, message: string): void {
  }
  onAcquireFormState(want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }
}
