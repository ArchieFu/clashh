import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import {
  BACKUP_HEADER_SIZE, BACKUP_IV_SIZE, BACKUP_KDF_ITERATIONS, BACKUP_MAX_PAYLOAD,
  BACKUP_SALT_SIZE, BACKUP_TAG_SIZE, buildBackupHeader, parseBackupHeader, backupPayloadFits
} from './BackupFormat';

const CHUNK_SIZE = 256 * 1024;
const CIPHER_ALGORITHM = 'AES256|GCM|NoPadding';

async function deriveBackupKey(password: string, salt: Uint8Array): Promise<cryptoFramework.SymKey> {
  const secret = new util.TextEncoder().encodeInto(password);
  try {
    const spec: cryptoFramework.PBKDF2Spec = {
      algName: 'PBKDF2',
      password: secret,
      salt: salt,
      iterations: BACKUP_KDF_ITERATIONS,
      keySize: 32
    };
    const bytes = await cryptoFramework.createKdf('PBKDF2|SHA256').generateSecret(spec);
    try {
      return await cryptoFramework.createSymKeyGenerator('AES256').convertKey(bytes);
    } finally {
      bytes.data.fill(0);
    }
  } finally {
    secret.fill(0);
  }
}

export async function sealBackup(plain: Uint8Array, password: string): Promise<Uint8Array> {
  if (!backupPayloadFits(plain.byteLength)) throw new Error('backup_too_large');
  const random = cryptoFramework.createRandom();
  const salt = random.generateRandomSync(BACKUP_SALT_SIZE).data;
  const iv = random.generateRandomSync(BACKUP_IV_SIZE).data;
  const header = buildBackupHeader(salt, iv);
  const key = await deriveBackupKey(password, salt);
  const params: cryptoFramework.GcmParamsSpec = {
    algName: 'GcmParamsSpec',
    iv: { data: iv },
    aad: { data: header },
    authTag: { data: new Uint8Array(BACKUP_TAG_SIZE) }
  };
  const cipher = cryptoFramework.createCipher(CIPHER_ALGORITHM);
  await cipher.init(cryptoFramework.CryptoMode.ENCRYPT_MODE, key, params);
  const result = new Uint8Array(BACKUP_HEADER_SIZE + plain.length + BACKUP_TAG_SIZE);
  result.set(header);
  let written = BACKUP_HEADER_SIZE;
  for (let begin = 0; begin < plain.length; begin += CHUNK_SIZE) {
    const part = plain.slice(begin, Math.min(begin + CHUNK_SIZE, plain.length));
    try {
      const block = await cipher.update({ data: part });
      if (block !== null && block !== undefined) {
        result.set(block.data, written);
        written += block.data.length;
      }
    } finally {
      part.fill(0);
    }
  }
  // GcmParamsSpec 模式下，doFinal 的末尾 16 字节是认证标签。
  const final = await cipher.doFinal(null);
  if (final.data.length < BACKUP_TAG_SIZE || written + final.data.length !== result.length) {
    throw new Error('backup_encryption_failed');
  }
  result.set(final.data, written);
  return result;
}

export async function openBackup(data: Uint8Array, password: string): Promise<Uint8Array> {
  const header = parseBackupHeader(data);
  const cipherEnd = data.length - BACKUP_TAG_SIZE;
  const plain = new Uint8Array(cipherEnd - BACKUP_HEADER_SIZE);
  const params: cryptoFramework.GcmParamsSpec = {
    algName: 'GcmParamsSpec',
    iv: { data: header.iv },
    aad: { data: header.authenticated },
    authTag: { data: data.slice(cipherEnd) }
  };
  try {
    const key = await deriveBackupKey(password, header.salt);
    const cipher = cryptoFramework.createCipher(CIPHER_ALGORITHM);
    await cipher.init(cryptoFramework.CryptoMode.DECRYPT_MODE, key, params);
    let written = 0;
    for (let begin = BACKUP_HEADER_SIZE; begin < cipherEnd; begin += CHUNK_SIZE) {
      const block = await cipher.update({ data: data.slice(begin, Math.min(begin + CHUNK_SIZE, cipherEnd)) });
      if (block !== null && block !== undefined) {
        try {
          plain.set(block.data, written);
          written += block.data.length;
        } finally {
          block.data.fill(0);
        }
      }
    }
    // 认证未成功前，即便 update 已给出字节也不允许解析、显示或写盘。
    const final = await cipher.doFinal(null);
    if (final !== null && final !== undefined) {
      try {
        plain.set(final.data, written);
        written += final.data.length;
      } finally {
        final.data.fill(0);
      }
    }
    if (written !== plain.length) throw new Error('backup_auth_failed');
    return plain;
  } catch (_) {
    plain.fill(0);
    throw new Error('backup_auth_failed');
  }
}
