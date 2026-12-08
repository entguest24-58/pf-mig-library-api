import { Router } from "express";
import { requireAdmin, requireAuth } from "../auth";
import { books } from "../db";
import { activeLoansFor, addBook, findBook, searchBooks, validateBook, withAvailability } from "../services/catalogue";

export const booksRouter = Router();

booksRouter.get("/", (req, res) => {
  res.json(searchBooks(req.query.q as string | undefined));
});

booksRouter.get("/:id", (req, res) => {
  const book = findBook(Number(req.params.id));
  if (!book) return res.status(404).json({ error: "book not found" });
  res.json(withAvailability(book));
});

booksRouter.post("/", requireAuth, requireAdmin, (req, res) => {
  const problem = validateBook(req.body);
  if (problem) return res.status(400).json({ error: problem });
  const book = addBook(req.body.title.trim(), req.body.author.trim(), req.body.copies);
  res.status(201).json(withAvailability(book));
});

booksRouter.delete("/:id", requireAuth, requireAdmin, (req, res) => {
  const book = findBook(Number(req.params.id));
  if (!book) return res.status(404).json({ error: "book not found" });
  if (activeLoansFor(book.id) > 0) return res.status(409).json({ error: "book has copies on loan" });
  books.splice(books.indexOf(book), 1);
  res.status(204).end();
});
