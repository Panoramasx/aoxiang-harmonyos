import { common } from '@kit.AbilityKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { AppPreferences } from '../data/AppPreferences';
import { CardDataService } from './CardDataService';

export class CardUpdateService {
  static async updateAll(context: common.Context): Promise<void> {
    await CardDataService.refreshSnapshot(context);
    const preferences = await AppPreferences.open(context);
    const raw = await preferences.getString('form_ids', '[]');
    let ids: string[] = [];
    try { ids = JSON.parse(raw) as string[]; } catch (error) { ids = []; }
    for (let i = 0; i < ids.length; i++) {
      const formName = await preferences.getString('form_name_' + ids[i], 'overview');
      const formDimension = await preferences.getNumber('form_dimension_' + ids[i], 0);
      try {
        const data = await CardDataService.load(context, formName, formDimension);
        await formProvider.updateForm(ids[i], formBindingData.createFormBindingData(data));
      } catch (error) {
      }
    }
  }
}
