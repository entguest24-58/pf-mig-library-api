import { Loan, loans, newLoanId, User } from "../db";
import { activeLoansFor, findBook } from "./catalogue";

export const MAX_ACTIVE_LOANS = 2;
export const LOAN_DAYS = 14;

export class LendingError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

export function borrow(user: User, bookId: number): Loan {
  const book = findBook(bookId);
  if (!book) throw new LendingError(404, "book not found");
  if (activeLoansFor(book.id) >= book.copies) throw new LendingError(409, "no copies available");
  if (loansOf(user).filter((l) => l.returnedAt === null).length >= MAX_ACTIVE_LOANS) {
    throw new LendingError(409, `members can have at most ${MAX_ACTIVE_LOANS} books on loan`);
  }
  const now = new Date();
  const due = new Date(now.getTime() + LOAN_DAYS * 24 * 60 * 60 * 1000);
  const loan: Loan = {
    id: newLoanId(), userId: user.id, bookId, borrowedAt: now.toISOString(), dueAt: due.toISOString(), returnedAt: null,
  };
  loans.push(loan);
  return loan;
}

export function giveBack(user: User, loanId: number): Loan {
  const loan = loans.find((l) => l.id === loanId);
  if (!loan || (loan.userId !== user.id && user.role !== "admin")) throw new LendingError(404, "loan not found");
  if (loan.returnedAt) throw new LendingError(409, "loan already returned");
  loan.returnedAt = new Date().toISOString();
  return loan;
}

export function loansOf(user: User): Loan[] {
  return loans.filter((l) => l.userId === user.id);
}

export function overdueLoans(at: Date = new Date()): Loan[] {
  return loans.filter((l) => l.returnedAt === null && new Date(l.dueAt) < at);
}
