import { createHash, createPrivateKey, createPublicKey, sign } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { writeFile } from 'node:fs/promises';

const { VERSION, TAG, GITHUB_REPOSITORY, WINDOWS_UPDATE_ED25519_KEY, WINDOWS_UPDATE_PUBLIC_KEY } = process.env;
const key = createPrivateKey({ key: Buffer.from(WINDOWS_UPDATE_ED25519_KEY, 'base64'), format: 'der', type: 'pkcs8' });
if (key.asymmetricKeyType !== 'ed25519' || createPublicKey(key).export({ format: 'jwk' }).x !== WINDOWS_UPDATE_PUBLIC_KEY)
  throw new Error('Release key does not match the public key in the app');

const filename = `CafePOS-setup-${VERSION}.exe`;
const hash = createHash('sha256');
for await (const chunk of createReadStream(`build/installer/${filename}`)) hash.update(chunk);
const sha256 = hash.digest('hex');
const url = `https://github.com/${GITHUB_REPOSITORY}/releases/download/${TAG}/${filename}`;
const payload = JSON.stringify(['tawla-windows-update-v1', VERSION, url, sha256]);
const signature = sign(null, Buffer.from(payload), key).toString('base64');
await writeFile('build/installer/latest.json', JSON.stringify({version: VERSION, url, sha256, signature}));
