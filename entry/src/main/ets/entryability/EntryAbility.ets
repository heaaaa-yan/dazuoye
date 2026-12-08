import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    AppStorage.setOrCreate('appForeground', true);
    hilog.info(DOMAIN, 'CoffeeAbility', '%{public}s', 'Coffee application created');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Keep content inside system safe areas and use legible dark system icons.
    const mainWindow = windowStage.getMainWindowSync();
    mainWindow.setWindowSystemBarProperties({
      statusBarColor: '#F8F5EF',
      navigationBarColor: '#F8F5EF',
      statusBarContentColor: '#30251F',
      navigationBarContentColor: '#30251F'
    }).catch(() => {
      hilog.warn(DOMAIN, 'CoffeeAbility', '%{public}s', 'System bar styling unavailable');
    });

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    AppStorage.setOrCreate('appForeground', true);
    hilog.info(DOMAIN, 'CoffeeAbility', '%{public}s', 'Coffee application in foreground');
  }

  onBackground(): void {
    // Index observes this value and pauses the simulator rather than brewing unseen.
    AppStorage.setOrCreate('appForeground', false);
    hilog.info(DOMAIN, 'CoffeeAbility', '%{public}s', 'Coffee application in background');
  }
}
