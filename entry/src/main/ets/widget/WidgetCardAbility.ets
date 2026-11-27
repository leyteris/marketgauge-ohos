/** 桌面卡片能力：提供数据并跟随主应用刷新。 */
import { FormExtensionAbility, formBindingData, formProvider } from '@kit.FormKit';
import { Configuration, Want } from '@kit.AbilityKit';
import { MarketRepository } from '../common/MarketRepository';
import { WidgetDataBuilder } from '../common/WidgetDataBuilder';

const FORM_ID_KEY: string = 'ohos.extra.param.key.form_identity';

export default class WidgetCardAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const params = want.parameters;
    if (params) {
      const value = params[FORM_ID_KEY];
      if (value !== undefined && value !== null) {
        const formId: string = String(value);
        if (formId.length > 0) {
          WidgetDataBuilder.registerForm(this.context, formId);
        }
      }
    }
    const data = MarketRepository.load(this.context);
    return formBindingData.createFormBindingData(
      WidgetDataBuilder.buildForContext(this.context, data)
    );
  }

  onUpdateForm(formId: string): void {
    try {
      const data = MarketRepository.load(this.context);
      const binding: formBindingData.FormBindingData =
        formBindingData.createFormBindingData(
          WidgetDataBuilder.buildForContext(this.context, data)
        );
      formProvider.updateForm(formId, binding).catch(() => {
        // 卡片已被移除时忽略
      });
    } catch (error) {
      // 数据不可用时保留上一版卡片
    }
  }

  onRemoveForm(formId: string): void {
    WidgetDataBuilder.unregisterForm(this.context, formId);
  }

  /** 系统切换深浅色时，重新推送一次，让语义色与系统资源同步。 */
  onConfigurationUpdate(newConfig: Configuration): void {
    try {
      WidgetDataBuilder.pushToWidgets(this.context, MarketRepository.load(this.context));
    } catch (error) {
      // 数据不可用时忽略
    }
  }

  onDestroy(): void {
    // 释放资源
  }
}
