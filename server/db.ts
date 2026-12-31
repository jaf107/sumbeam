export interface Db {
  query<T = Record<string, unknown>>(sql: string, params?: unknown[]): Promise<T[]>;
  transaction<T>(work: (db: Db) => Promise<T>): Promise<T>;
}

/** True once the person's data is on their devices and our server stopped reading for them (docs/move-day.md). */
export const hasMoved = async (db: Db, userId: string): Promise<boolean> =>
  (await db.query('select 1 from public.moved_off_server where user_id = $1', [userId])).length > 0;
