/** Turns an email into the plain text the reader expects, and hides long numbers before anything is saved. */

interface Part {
  mimeType?: string;
  body?: { data?: string };
  parts?: Part[];
}

export interface GmailMessage {
  id: string;
  internalDate: string;
  payload: Part & { headers?: { name: string; value: string }[] };
}

const ENTITIES: Record<string, string> = { nbsp: ' ', amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", bull: '•', copy: '©', mdash: '—', ndash: '–' };

const decodeEntities = (s: string) =>
  s.replace(/&(?:#(\d+)|#x([0-9a-f]+)|([a-z]+));/gi, (all, dec, hex, name) => {
    if (name) return ENTITIES[name.toLowerCase()] ?? all;
    const code = dec ? Number(dec) : parseInt(hex, 16);
    return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : ' ';
  });

const ROW = '\u0001'; // a line break that came from a table row and must survive its parent cell

export function htmlToText(html: string): string {
  let s = html
    .replace(/<!--[\s\S]*?-->/g, ' ')
    .replace(/<(style|script|head|title)\b[\s\S]*?<\/\1\s*>/gi, ' ')
    .replace(/\s+/g, ' ');

  const cellText = (cell: string) => cell.replace(/<br\s*\/?>|<\/(?:p|div)>/gi, '\n').replace(/<[^>]+>/g, '').trim();
  const renderTable = (table: string) =>
    ROW + table.split(/<tr\b[^>]*>/i).slice(1).map((row) => {
      const cells = row.split(/<t[dh]\b[^>]*>/i).slice(1).map(cellText).filter((c) => c.replace(/&nbsp;/g, '').trim());
      if (cells.length < 2 || cells.some((c) => c.includes(ROW))) return cells.join('\n');
      return `| ${cells.map((c) => c.replace(/\s+/g, ' ').replaceAll('|', '/')).join(' | ')} |`;
    }).filter(Boolean).join(ROW) + ROW;

  // Innermost tables first, because emails use tables inside tables for layout.
  const innermost = /<table\b(?:(?!<table\b)[\s\S])*?<\/table\s*>/gi;
  for (let before = ''; before !== s;) {
    before = s;
    s = s.replace(innermost, renderTable);
  }
  return decodeEntities(s.replace(/<br\s*\/?>|<\/(?:p|div|tr|h\d|li)>/gi, '\n').replace(/<[^>]+>/g, ''))
    .replaceAll(ROW, '\n')
    .split('\n').map((l) => l.replace(/[^\S\n]+/g, ' ').trim()).filter(Boolean).join('\n');
}

function decodeBody(data: string): string {
  const bytes = Uint8Array.from(atob(data.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
  return new TextDecoder().decode(bytes);
}

function findPart(part: Part, type: string): string | undefined {
  if (part.mimeType === type && part.body?.data) return decodeBody(part.body.data);
  for (const p of part.parts ?? []) {
    const hit = findPart(p, type);
    if (hit) return hit;
  }
  return undefined;
}

export function emailText(message: GmailMessage): string {
  const html = findPart(message.payload, 'text/html');
  return html ? htmlToText(html) : (findPart(message.payload, 'text/plain') ?? '');
}

export function emailSender(message: GmailMessage): string {
  const from = message.payload.headers?.find((h) => h.name.toLowerCase() === 'from')?.value ?? '';
  return (/<([^<>]+)>\s*$/.exec(from)?.[1] ?? from).trim().toLowerCase();
}

/** Keeps the last four digits of card, account and phone numbers. Dates and amounts are shorter, so they stay. */
export function maskLongNumbers(text: string): string {
  return text.replace(/(?<![A-Za-z0-9*])\d[\d-]{8,}\d(?![\d*])/g, (n) => {
    const digits = n.replaceAll('-', '');
    return digits.length < 10 ? n : '*'.repeat(digits.length - 4) + digits.slice(-4);
  });
}
