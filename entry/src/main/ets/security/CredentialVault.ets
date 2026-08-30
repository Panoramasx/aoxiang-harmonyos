import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { huks } from '@kit.UniversalKeystoreKit';
import { util } from '@kit.ArkTS';
import { AppConstants } from '../common/AppConstants';
import { AppPreferences } from '../data/AppPreferences';

export class CampusCredentials {
  username: string;
  password: string;

  constructor(username: string, password: string) {
    this.username = username;
    this.password = password;
  }
}

export class CredentialVault {
  private preferences: AppPreferences;

  constructor(preferences: AppPreferences) {
    this.preferences = preferences;
  }

  async save(credentials: CampusCredentials): Promise<void> {
    await this.ensureKey();
    const random = cryptoFramework.createRandom();
    const nonce = (await random.generateRandom(12)).data;
    const plain = new util.TextEncoder().encodeInto(credentials.username + '\n' + credentials.password);
    const cipher = await this.crypt(huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT, nonce, plain);
    const base64 = new util.Base64Helper();
    await this.preferences.setString('credentials_payload',
      base64.encodeToStringSync(nonce) + ':' + base64.encodeToStringSync(cipher));
    await this.preferences.setBoolean('credentials_verified', true);
    await this.preferences.setNumber('credential_failure_count', 0);
  }

  async load(): Promise<CampusCredentials | null> {
    const payload = await this.preferences.getString('credentials_payload', '');
    if (payload.length === 0 || !(await huks.isKeyItemExist(AppConstants.CREDENTIAL_ALIAS, {}))) {
      return null;
    }
    const separator = payload.indexOf(':');
    if (separator <= 0) {
      return null;
    }
    try {
      const base64 = new util.Base64Helper();
      const nonce = base64.decodeSync(payload.substring(0, separator));
      const cipher = base64.decodeSync(payload.substring(separator + 1));
      const plain = await this.crypt(huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT, nonce, cipher);
      const value = util.TextDecoder.create('utf-8').decodeToString(plain);
      const line = value.indexOf('\n');
      if (line <= 0) {
        return null;
      }
      return new CampusCredentials(value.substring(0, line), value.substring(line + 1));
    } catch (error) {
      return null;
    }
  }

  async clear(): Promise<void> {
    if (await huks.isKeyItemExist(AppConstants.CREDENTIAL_ALIAS, {})) {
      await huks.deleteKeyItem(AppConstants.CREDENTIAL_ALIAS, {});
    }
    await this.preferences.clearSessionFlags();
  }

  private async ensureKey(): Promise<void> {
    if (await huks.isKeyItemExist(AppConstants.CREDENTIAL_ALIAS, {})) {
      return;
    }
    const options: huks.HuksOptions = {
      properties: [
        { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_AES },
        { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: 256 },
        { tag: huks.HuksTag.HUKS_TAG_PURPOSE,
          value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT | huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT },
        { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
        { tag: huks.HuksTag.HUKS_TAG_BLOCK_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM }
      ]
    };
    await huks.generateKeyItem(AppConstants.CREDENTIAL_ALIAS, options);
  }

  private async crypt(purpose: huks.HuksKeyPurpose, nonce: Uint8Array, input: Uint8Array): Promise<Uint8Array> {
    const options: huks.HuksOptions = {
      properties: [
        { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_AES },
        { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: purpose },
        { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
        { tag: huks.HuksTag.HUKS_TAG_BLOCK_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
        { tag: huks.HuksTag.HUKS_TAG_NONCE, value: nonce },
        { tag: huks.HuksTag.HUKS_TAG_AE_TAG_LEN, value: 128 }
      ]
    };
    const session = await huks.initSession(AppConstants.CREDENTIAL_ALIAS, options);
    const finishOptions: huks.HuksOptions = {
      properties: options.properties,
      inData: input
    };
    try {
      const result = await huks.finishSession(session.handle, finishOptions);
      return result.outData === undefined ? new Uint8Array() : result.outData;
    } catch (error) {
      await huks.abortSession(session.handle, options);
      throw new Error('HUKS cryptographic operation failed');
    }
  }
}
