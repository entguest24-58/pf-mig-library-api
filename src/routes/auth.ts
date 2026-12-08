import { Router } from "express";
import { AuthedRequest, login, requireAuth } from "../auth";

export const authRouter = Router();

authRouter.post("/login", (req, res) => {
  const { email, password } = req.body || {};
  if (typeof email !== "string" || typeof password !== "string") {
    return res.status(400).json({ error: "email and password are required" });
  }
  const token = login(email, password);
  if (!token) return res.status(401).json({ error: "invalid email or password" });
  res.json({ token });
});

authRouter.get("/me", requireAuth, (req: AuthedRequest, res) => {
  const { id, email, name, role } = req.user!;
  res.json({ id, email, name, role });
});
