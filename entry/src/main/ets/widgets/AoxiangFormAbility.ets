import { Want } from '@kit.AbilityKit';
import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import { AppPreferences } from '../data/AppPreferences';
import { CardBindingData, CardDataService } from './CardDataService';

export default class AoxiangFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const formId = this.wantString(want, formInfo.FormParam.IDENTITY_KEY);
    const formName = this.wantString(want, formInfo.FormParam.NAME_KEY);
    const formDimension = this.wantNumber(want, formInfo.FormParam.DIMENSION_KEY);
    this.rememberAndRefresh(formId, formName, formDimension).catch(() => {});
    return formBindingData.createFormBindingData(new CardBindingData());
  }
  onUpdateForm(formId: string): void {
    this.refresh(formId).catch(() => {});
  }
  onRemoveForm(formId: string): void {
    AppPreferences.open(this.context).then(async (preferences: AppPreferences) => {
      await preferences.remove('form_name_' + formId);
      await preferences.remove('form_dimension_' + formId);
      const ids = await this.formIds(preferences);
      await preferences.setString('form_ids', JSON.stringify(ids.filter((value: string) => value !== formId)));
    }).catch(() => {});
  }
  onFormEvent(formId: string, message: string): void {
  }
  onAcquireFormState(want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }

  private async rememberAndRefresh(formId: string, formName: string, formDimension: number): Promise<void> {
    if (formId.length === 0 || formName.length === 0) return;
    const preferences = await AppPreferences.open(this.context);
    await preferences.setString('form_name_' + formId, formName);
    await preferences.setNumber('form_dimension_' + formId, formDimension);
    const ids = await this.formIds(preferences);
    if (!ids.includes(formId)) {
      ids.push(formId); await preferences.setString('form_ids', JSON.stringify(ids));
    }
    await this.update(formId, formName, formDimension);
  }

  private async refresh(formId: string): Promise<void> {
    const preferences = await AppPreferences.open(this.context);
    const formName = await preferences.getString('form_name_' + formId, 'overview');
    const formDimension = await preferences.getNumber('form_dimension_' + formId, 0);
    await this.update(formId, formName, formDimension);
  }

  private async update(formId: string, formName: string, formDimension: number): Promise<void> {
    const data = await CardDataService.load(this.context, formName, formDimension);
    await formProvider.updateForm(formId, formBindingData.createFormBindingData(data));
  }

  private wantString(want: Want, key: string): string {
    if (want.parameters === undefined) return '';
    const value = want.parameters[key];
    return typeof value === 'string' ? value : '';
  }

  private wantNumber(want: Want, key: string): number {
    if (want.parameters === undefined) return 0;
    const value = want.parameters[key];
    return typeof value === 'number' ? value : Number(value ?? 0);
  }

  private async formIds(preferences: AppPreferences): Promise<string[]> {
    try { return JSON.parse(await preferences.getString('form_ids', '[]')) as string[]; }
    catch (error) { return []; }
  }
}
