export type Row = Record<string, string>;
export interface Db {
  one(sql: string, args: unknown[]): Promise<Row | undefined>;
  many(sql: string, args: unknown[]): Promise<Row[]>;
}
export declare const db: Db;
