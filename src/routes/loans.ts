import { Response, Router } from "express";
import { AuthedRequest, requireAdmin, requireAuth } from "../auth";
import { borrow, giveBack, LendingError, loansOf, overdueLoans } from "../services/lending";

export const loansRouter = Router();

function fail(res: Response, err: unknown) {
  if (err instanceof LendingError) return res.status(err.status).json({ error: err.message });
  throw err;
}

loansRouter.get("/", requireAuth, (req: AuthedRequest, res) => {
  res.json(loansOf(req.user!));
});

loansRouter.get("/overdue", requireAuth, requireAdmin, (_req, res) => {
  res.json(overdueLoans());
});

loansRouter.post("/", requireAuth, (req: AuthedRequest, res) => {
  const bookId = Number(req.body?.bookId);
  if (!Number.isInteger(bookId)) return res.status(400).json({ error: "bookId is required" });
  try {
    res.status(201).json(borrow(req.user!, bookId));
  } catch (err) {
    fail(res, err);
  }
});

loansRouter.post("/:id/return", requireAuth, (req: AuthedRequest, res) => {
  try {
    res.json(giveBack(req.user!, Number(req.params.id)));
  } catch (err) {
    fail(res, err);
  }
});
