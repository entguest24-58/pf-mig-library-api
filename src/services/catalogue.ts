import { Book, books, loans, newBookId } from "../db";

export function activeLoansFor(bookId: number): number {
  return loans.filter((l) => l.bookId === bookId && l.returnedAt === null).length;
}

export function withAvailability(book: Book) {
  return { ...book, available: book.copies - activeLoansFor(book.id) };
}

export function findBook(id: number): Book | undefined {
  return books.find((b) => b.id === id);
}

export function searchBooks(q: string | undefined) {
  const term = (q || "").trim().toLowerCase();
  return books
    .filter((b) => !term || b.title.toLowerCase().includes(term) || b.author.toLowerCase().includes(term))
    .map(withAvailability);
}

export function addBook(title: string, author: string, copies: number): Book {
  const book = { id: newBookId(), title, author, copies };
  books.push(book);
  return book;
}

export function validateBook(body: any): string | null {
  if (typeof body?.title !== "string" || !body.title.trim()) return "title is required";
  if (typeof body?.author !== "string" || !body.author.trim()) return "author is required";
  if (!Number.isInteger(body?.copies) || body.copies < 1) return "copies must be a whole number of at least 1";
  return null;
}
