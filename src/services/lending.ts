import { Loan, loans, newLoanId, User } from "../db";
import { activeLoansFor, findBook } from "./catalogue";

export class LendingError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

export function borrow(user: User, bookId: number): Loan {
  const book = findBook(bookId);
  if (!book) throw new LendingError(404, "book not found");
  if (activeLoansFor(book.id) >= book.copies) throw new LendingError(409, "no copies available");
  if (loans.some((l) => l.userId === user.id && l.bookId === bookId && l.returnedAt === null)) {
    throw new LendingError(409, "you already have this book");
  }
  const loan: Loan = { id: newLoanId(), userId: user.id, bookId, borrowedAt: new Date().toISOString(), returnedAt: null };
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
