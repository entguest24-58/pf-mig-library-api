import { createHash } from "crypto";

export type Role = "admin" | "member";
export interface User { id: number; email: string; passwordHash: string; role: Role; name: string }
export interface Book { id: number; title: string; author: string; copies: number }
export interface Loan { id: number; userId: number; bookId: number; borrowedAt: string; dueAt: string; returnedAt: string | null }

export function hashPassword(password: string): string {
  return createHash("sha256").update(password).digest("hex");
}

export const users: User[] = [
  { id: 1, email: "admin@library.test", passwordHash: hashPassword("admin-pass"), role: "admin", name: "Ada Admin" },
  { id: 2, email: "mia@library.test", passwordHash: hashPassword("mia-pass"), role: "member", name: "Mia Member" },
  { id: 3, email: "leo@library.test", passwordHash: hashPassword("leo-pass"), role: "member", name: "Leo Member" },
];

export const books: Book[] = [
  { id: 1, title: "The Pragmatic Programmer", author: "Hunt & Thomas", copies: 2 },
  { id: 2, title: "Refactoring", author: "Martin Fowler", copies: 1 },
  { id: 3, title: "Clean Architecture", author: "Robert C. Martin", copies: 3 },
];

export const loans: Loan[] = [];

let nextBookId = books.length + 1;
let nextLoanId = 1;

export function newBookId(): number {
  return nextBookId++;
}

export function newLoanId(): number {
  return nextLoanId++;
}
