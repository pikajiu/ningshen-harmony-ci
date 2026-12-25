import { authentication } from '@kit.AccountKit';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'HuaweiAuth';

export interface HuaweiAuthResult {
  ok: boolean;
  authorizationCode: string;
  errorMessage: string;
}

/**
 * 封装 HarmonyOS Account Kit 基础华为账号授权登录。
 * 仅请求一次性 authorizationCode 交由服务端换取 unionID，不申请手机号权限。
 */
export class HuaweiAuthHelper {
  static async requestAuthorizationCode(context: common.Context): Promise<HuaweiAuthResult> {
    try {
      const provider: authentication.HuaweiIDProvider = new authentication.HuaweiIDProvider();
      const loginRequest: authentication.LoginWithHuaweiIDRequest = provider.createLoginWithHuaweiIDRequest();
      loginRequest.forceLogin = true;
      const expectedState: string = util.generateRandomUUID();
      loginRequest.state = expectedState;

      const controller: authentication.AuthenticationController = new authentication.AuthenticationController(context);
      const data: authentication.AuthenticationResponse = await controller.executeRequest(loginRequest);
      const response: authentication.LoginWithHuaweiIDResponse = data as authentication.LoginWithHuaweiIDResponse;
      if (response.state !== undefined && response.state !== expectedState) {
        const mismatch: HuaweiAuthResult = {
          ok: false,
          authorizationCode: '',
          errorMessage: '登录校验未通过，请重试'
        };
        return mismatch;
      }
      const code: string = response.data?.authorizationCode ?? '';
      if (code.length === 0) {
        const empty: HuaweiAuthResult = {
          ok: false,
          authorizationCode: '',
          errorMessage: '未获取到华为账号授权码，请重试'
        };
        return empty;
      }
      const success: HuaweiAuthResult = {
        ok: true,
        authorizationCode: code,
        errorMessage: ''
      };
      return success;
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      hilog.warn(0x0000, TAG, '华为账号授权失败：code=%{public}s msg=%{public}s',
        String(err?.code ?? ''), String(err?.message ?? e));
      let msg: string = '华为账号登录未完成，请确认已登录华为账号并重试';
      if (err?.code === 1001502012 || err?.code === 1001502001) {
        msg = '已取消华为账号登录';
      } else if (err?.code === 1001500001 || err?.code === 1001500002) {
        msg = '应用尚未完成华为账号服务配置，请稍后再试';
      } else if (err?.code === 1001502005) {
        msg = '网络连接异常，请检查网络后重试';
      }
      const fail: HuaweiAuthResult = {
        ok: false,
        authorizationCode: '',
        errorMessage: msg
      };
      return fail;
    }
  }
}
