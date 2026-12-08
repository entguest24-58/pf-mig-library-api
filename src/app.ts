import express from "express";
import { authRouter } from "./routes/auth";
import { booksRouter } from "./routes/books";
import { loansRouter } from "./routes/loans";

export function createApp() {
  const app = express();
  app.use(express.json());
  app.get("/health", (_req, res) => res.json({ status: "ok" }));
  app.use("/auth", authRouter);
  app.use("/books", booksRouter);
  app.use("/loans", loansRouter);
  return app;
}
