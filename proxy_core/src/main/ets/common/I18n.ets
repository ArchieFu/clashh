// I18n：给无法直接使用 $r 的服务、ViewModel 与 RPC 核心提供按当前系统/应用语言取文案的工具。
// 由各 Ability 在 onCreate 时注入 resourceManager；未初始化时返回资源键名，便于测试与排查缺漏。

import { resourceManager } from '@kit.LocalizationKit';

export type I18nResolver = (
  name: string,
  arg1?: string | number,
  arg2?: string | number,
  arg3?: string | number,
  arg4?: string | number
) => string;

export class I18n {
  private static manager: resourceManager.ResourceManager | null = null;
  private static resolver: I18nResolver | null = null;

  static init(manager: resourceManager.ResourceManager): void {
    I18n.manager = manager;
    I18n.resolver = null;
  }

  static setResolver(resolver: I18nResolver | null): void {
    I18n.resolver = resolver;
  }

  static t(name: string, arg1?: string | number, arg2?: string | number, arg3?: string | number,
    arg4?: string | number): string {
    const resolver = I18n.resolver;
    if (resolver !== null) {
      return resolver(name, arg1, arg2, arg3, arg4);
    }
    const manager = I18n.manager;
    if (manager === null) {
      return name;
    }
    try {
      if (arg1 === undefined) {
        return manager.getStringByNameSync(name);
      }
      if (arg2 === undefined) {
        return manager.getStringByNameSync(name, arg1);
      }
      if (arg3 === undefined) {
        return manager.getStringByNameSync(name, arg1, arg2);
      }
      if (arg4 === undefined) {
        return manager.getStringByNameSync(name, arg1, arg2, arg3);
      }
      return manager.getStringByNameSync(name, arg1, arg2, arg3, arg4);
    } catch (error) {
      return name;
    }
  }
}
