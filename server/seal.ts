/**
 * Encrypts message text before it reaches the database. The key is only in the function's secrets, so a stolen copy
 * of the database doesn't reveal the messages.
 */
export interface Seal {
  close(text: string, userId: string): Promise<string>;
  open(sealed: string, userId: string): Promise<string>;
}

const IV_BYTES = 12;

/** `key` is 32 random bytes in base64, made with `openssl rand -base64 32`. */
export async function seal(key: string): Promise<Seal> {
  const bytes = Uint8Array.from(atob(key), (c) => c.charCodeAt(0));
  if (bytes.length !== 32) throw new Error('MESSAGE_KEY must be 32 bytes in base64.');
  const secret = await crypto.subtle.importKey('raw', bytes, 'AES-GCM', false, ['encrypt', 'decrypt']);
  // Tying the text to its owner means a row copied to someone else can't be opened as theirs.
  const settings = (iv: Uint8Array<ArrayBuffer>, userId: string) => ({ name: 'AES-GCM', iv, additionalData: new TextEncoder().encode(userId) });

  return {
    async close(text, userId) {
      const iv = crypto.getRandomValues(new Uint8Array(IV_BYTES));
      const hidden = new Uint8Array(await crypto.subtle.encrypt(settings(iv, userId), secret, new TextEncoder().encode(text)));
      let raw = '';
      for (const byte of [...iv, ...hidden]) raw += String.fromCharCode(byte);
      return btoa(raw);
    },
    async open(sealed, userId) {
      const all = Uint8Array.from(atob(sealed), (c) => c.charCodeAt(0));
      const text = await crypto.subtle.decrypt(settings(all.slice(0, IV_BYTES), userId), secret, all.slice(IV_BYTES));
      return new TextDecoder().decode(text);
    },
  };
}
