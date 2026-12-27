import type { Db } from './db.ts';
import { explain, type Piece } from './reader.ts';
import type { Seal } from './seal.ts';

const KEEP_TEXT_DAYS = 90; // as in private.clean_up

/** The words that decided how a message was read, ready to be saved. They outlive its text, so nothing else is in them. */
export async function keptPieces(seal: Seal, userId: string, text: string, receivedAt: string): Promise<string> {
  const pieces = explain(text, receivedAt).pieces.map(({ what, words, says }) => ({ what, words, says }));
  return await seal.close(JSON.stringify(pieces), userId);
}

export interface Why {
  channel: string;
  sender: string;
  receivedAt: string;
  /** Null once it is deleted. */
  text: string | null;
  /** Null while there is a text, and for an email that was too old to save its text at all. */
  deletedAt: string | null;
  /** In the order of the text. Without the text they have no places. */
  pieces: Piece[];
}

/** One message of this person, and what Sumbeam used of it. */
export async function whyMessage(db: Db, seal: Seal, userId: string, id: string | null): Promise<Why | undefined> {
  const [row] = await db.query<{ channel: string; sender: string; received_at: Date | string; created_at: Date | string; body: string | null; pieces: string | null }>(
    `select m.channel, m.sender, m.received_at, m.created_at, m.body, r.pieces from public.messages m
     left join public.readings r on r.message_id = m.id where m.user_id = $1 and m.id::text = $2`, [userId, id]);
  if (!row) return undefined;
  const receivedAt = new Date(row.received_at).toISOString();
  const about = { channel: row.channel, sender: row.sender, receivedAt };
  if (row.body) return { ...about, deletedAt: null, ...explain(await seal.open(row.body, userId), receivedAt) };

  const gone = new Date(new Date(row.received_at).getTime() + KEEP_TEXT_DAYS * 86_400_000);
  return {
    ...about, text: null, deletedAt: gone > new Date(row.created_at) ? gone.toISOString() : null,
    pieces: row.pieces ? JSON.parse(await seal.open(row.pieces, userId)) : [],
  };
}
